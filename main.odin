package main

import "core:fmt"
import "core:math"
import "core:math/linalg"
import rl "vendor:raylib"

// ldtk-level: Side Quest SQ1 - the level pipeline.
// Draw a tileset, paint a level with it in LDtk, and make this game read it.
//   TODO 1-2: outside the code - your tileset and your LDtk level (README.md)
//   TODO 3, 6, 7, 8: in this file
//   TODO 4, 5: in level.odin
//   TODO 9: one thing of your own (README.md)
// It runs before you do anything: a blue square on an empty screen.

WINDOW_W :: 1280
WINDOW_H :: 720
ZOOM :: 4 // each art pixel becomes a 4x4 block on screen - whole numbers only
TILE :: 16 // one tile of YOUR tileset, in pixels. Must match the LDtk grid.
SPEED :: 70.0 // world pixels per second
DASH_SPEED :: 220.0 // world pixels per second while dashing
DASH_TIME :: 0.18 // how long one dash lasts, in seconds
DASH_COOLDOWN :: 0.6 // wait this long after a dash before the next one

TILES_PATH :: #directory + "/assets/tiles.png"
HERO_PATH :: #directory + "/assets/hero.png"

HALF :: rl.Vector2{5, 5} // half the player's collision box, in world pixels
COIN_REACH :: 9.0 // how close the player must be to take a coin (or a flower)
WATER_SLOW :: 0.4 // TODO 9: in water the player moves at 40% speed

Player :: struct {
	pos:       rl.Vector2, // the CENTRE of the character, in world pixels
	dash_dir:  rl.Vector2, // direction of the current dash
	dash_left: f32, // seconds of dash remaining (0 = not dashing)
	cooldown:  f32, // seconds until the next dash is allowed
}

// May a box centred at `centre` be here? Test its four corners.
can_be_at :: proc(lv: ^Level, centre: rl.Vector2) -> bool {
	for dx in ([]f32{-HALF.x, HALF.x}) {
		for dy in ([]f32{-HALF.y, HALF.y}) {
			if solid_at(lv, centre + {dx, dy}) do return false
		}
	}
	return true
}

main :: proc() {
	rl.SetConfigFlags({.VSYNC_HINT})
	rl.InitWindow(WINDOW_W, WINDOW_H, "ldtk-level")
	defer rl.CloseWindow()

	// TODO 3: load your tileset ONCE, here - never inside the loop.
	tiles := rl.LoadTexture(TILES_PATH)
	defer rl.UnloadTexture(tiles)
	// Optional: your hero.png from sprite-hero, the same way.
	// hero := rl.LoadTexture(HERO_PATH)
	// defer rl.UnloadTexture(hero)

	level, level_ok := load_level()
	defer unload_level(&level)

	player := Player {
		pos = level.start,
	}
	cam := rl.Camera2D {
		offset = {WINDOW_W / 2, WINDOW_H / 2},
		target = player.pos,
		zoom   = ZOOM,
	}
	total_coins := len(level.coins)
	total_flowers := len(level.flowers)
	debug := false

	for !rl.WindowShouldClose() {
		// Cap the frame time: after a stall (e.g. dragging the window) one huge
		// dash step could otherwise jump right over a one-cell wall.
		dt := min(rl.GetFrameTime(), 0.05)

		// 1. INPUT
		move: rl.Vector2
		if rl.IsKeyDown(.A) || rl.IsKeyDown(.LEFT) do move.x -= 1
		if rl.IsKeyDown(.D) || rl.IsKeyDown(.RIGHT) do move.x += 1
		if rl.IsKeyDown(.W) || rl.IsKeyDown(.UP) do move.y -= 1
		if rl.IsKeyDown(.S) || rl.IsKeyDown(.DOWN) do move.y += 1
		move = linalg.normalize0(move)
		if rl.IsKeyPressed(.F1) || rl.IsKeyPressed(.TAB) do debug = !debug

		// F5 (or R): the level changed on disk, read it again. The ONE time loading
		// inside the loop is right - on a key press, not every frame.
		if rl.IsKeyPressed(.F5) || rl.IsKeyPressed(.R) {
			if fresh, fresh_ok := load_level(); fresh_ok {
				unload_level(&level)
				level, level_ok = fresh, true
				player.pos = level.start
				total_coins = len(level.coins)
				total_flowers = len(level.flowers)
			}
		}

		// 2. UPDATE
		// The game is won once every coin and flower is taken: the player stops until R reloads.
		won := level_ok && total_coins + total_flowers > 0 && len(level.coins) == 0 && len(level.flowers) == 0
		if won do move = {}
		step := move * SPEED * dt

		// Dash: Space or Shift while moving gives a short burst of speed in that
		// direction, then a cooldown. Walls still stop it (TODO 7 below).
		player.cooldown = max(player.cooldown - dt, 0)
		dash_pressed := rl.IsKeyPressed(.SPACE) || rl.IsKeyPressed(.LEFT_SHIFT) || rl.IsKeyPressed(.RIGHT_SHIFT)
		if dash_pressed && move != {} && player.cooldown == 0 {
			player.dash_dir, player.dash_left, player.cooldown = move, DASH_TIME, DASH_TIME + DASH_COOLDOWN
		}
		if won do player.dash_left = 0
		if player.dash_left > 0 {
			step = player.dash_dir * DASH_SPEED * dt
			player.dash_left = max(player.dash_left - dt, 0)
		}

		// TODO 9: water (value 2 on the Walls layer) slows every step, dashes included.
		in_water := water_at(&level, player.pos)
		if in_water do step *= WATER_SLOW

		// TODO 7: right now the player walks through walls. Only take the step
		// if can_be_at(&level, <the new position>) says yes. Do x and y
		// separately, so the player slides along a wall instead of sticking.
		if can_be_at(&level, player.pos + {step.x, 0}) do player.pos.x += step.x
		if can_be_at(&level, player.pos + {0, step.y}) do player.pos.y += step.y

		// TODO 8: take every coin the player is close enough to (COIN_REACH).
		// linalg.distance(a, b) is the distance between two points;
		// unordered_remove(&level.coins, i) removes coin i. Loop BACKWARDS
		// (#reverse for coin, i in level.coins) when you remove while looping.
		#reverse for coin, i in level.coins {
			if linalg.distance(player.pos, coin) <= COIN_REACH {
				unordered_remove(&level.coins, i)
			}
		}
		// TODO 9: flowers are collected the same way.
		#reverse for flower, i in level.flowers {
			if linalg.distance(player.pos, flower.pos) <= COIN_REACH {
				unordered_remove(&level.flowers, i)
			}
		}

		// Follow the player. Snap to whole SCREEN pixels so tiles do not shimmer.
		cam.target = {math.round(player.pos.x * ZOOM) / ZOOM, math.round(player.pos.y * ZOOM) / ZOOM}

		// 3. DRAW - back to front
		rl.BeginDrawing()
		rl.ClearBackground({24, 20, 37, 255})
		rl.BeginMode2D(cam)

		// TODO 6: draw the level. For every t in level.tiles, draw the
		// rectangle t.src of your tileset at t.pos:
		//     rl.DrawTextureRec(tiles, t.src, t.pos, rl.WHITE)
		for t in level.tiles do rl.DrawTextureRec(tiles, t.src, t.pos, rl.WHITE)

		// TODO 9: water is drawn as a blue tint over the Ground tiles; flowers use their own tile.
		for wet, i in level.water {
			if !wet do continue
			x, y := f32(i % level.cols) * level.grid, f32(i / level.cols) * level.grid
			rl.DrawRectangleRec({x, y, level.grid, level.grid}, {40, 120, 230, 150})
		}
		for f in level.flowers do rl.DrawTextureRec(tiles, f.src, f.pos - level.grid / 2, rl.WHITE)
		for coin in level.coins do rl.DrawCircleV(coin, 4, rl.GOLD)

		// The player. Optional: draw your hero.png instead of the square:
		//     w, h := f32(hero.width), f32(hero.height)
		//     rl.DrawTexturePro(hero, {0, 0, w, h}, {player.pos.x, player.pos.y, w, h}, {w / 2, h / 2}, 0, rl.WHITE)
		rl.DrawRectangleV(player.pos - HALF, HALF * 2, player.dash_left > 0 ? rl.SKYBLUE : rl.BLUE)

		if debug {
			for solid, i in level.solid {
				if !solid do continue
				x, y := f32(i % level.cols) * level.grid, f32(i / level.cols) * level.grid
				rl.DrawRectangleLinesEx({x, y, level.grid, level.grid}, 0.5, rl.RED)
			}
			rl.DrawRectangleLinesEx({player.pos.x - HALF.x, player.pos.y - HALF.y, HALF.x * 2, HALF.y * 2}, 0.5, rl.YELLOW)
		}
		rl.EndMode2D()

		// HUD: screen space, after EndMode2D
		if !level_ok {
			rl.DrawText("No level yet: paint one in LDtk and save it as levels/level.ldtk", 16, 16, 24, rl.WHITE)
		} else {
			rl.DrawText(fmt.ctprintf("coins %d / %d", total_coins - len(level.coins), total_coins), 16, 16, 30, rl.WHITE)
			rl.DrawText(fmt.ctprintf("flowers %d / %d", total_flowers - len(level.flowers), total_flowers), 16, 52, 30, rl.PINK)
		}
		if won {
			rl.DrawRectangle(0, 0, WINDOW_W, WINDOW_H, {0, 0, 0, 160})
			title :: "All coins and flowers collected!"
			hint :: "R: play again    Esc: quit"
			rl.DrawText(title, (WINDOW_W - rl.MeasureText(title, 60)) / 2, WINDOW_H / 2 - 60, 60, rl.GOLD)
			rl.DrawText(hint, (WINDOW_W - rl.MeasureText(hint, 30)) / 2, WINDOW_H / 2 + 20, 30, rl.WHITE)
		}
		rl.DrawText("WASD / arrows: move   Space/Shift: dash   F1/Tab: debug   F5/R: reload the level", 16, WINDOW_H - 36, 20, rl.LIGHTGRAY)
		rl.EndDrawing()
	}
}
