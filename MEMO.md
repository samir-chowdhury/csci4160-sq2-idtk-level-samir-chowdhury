# SQ2 memo — the level pipeline

## 1. Authoring and runtime

My authoring files are `assets/tiles.pxo` (the Pixelorama project, with its layers, including my first skyline drawing kept as hidden layers) and `levels/level.ldtk`, which I edit in LDtk. The game reads `assets/tiles.png` and `levels/level.ldtk`. The `.ldtk` file is both: LDtk writes it and `level.odin` parses the same JSON. If I deleted `tiles.pxo` I would lose the layers and only be able to touch up the flattened PNG; if I deleted `tiles.png` the game and LDtk would have nothing to draw, although the level layout would survive, because `level.ldtk` only stores which tile goes in each cell, never the pixels.

## 2. A promise you broke

My first `tiles.pxo` was one picture of a city skyline across the whole 64×32 canvas: buildings, lit windows and a red ground line crossing the cell borders. It looked fine in Pixelorama, but LDtk cuts the image into 16×16 cells, so every "tile" would have been a random slice of a building. The promise I broke was the grid: a tileset is a set of separate 16×16 squares that must each make sense on their own and repeat next to themselves. I found it when the file was checked against the grid before I imported it, and I redrew it as four tiles: asphalt, path, brick and a flower.

A second one came up while playing: a coin sat in a one-cell-tall gap in a building. My collision box is 10 px and the gap was 16 px, so I had to line up within 6 px to get in, and in practice I could not. Pressing Tab showed the wall outlines and made the problem obvious; I moved the coin out and made the
building solid again.

## 3. Looks and meaning

In the final level I have none, on purpose, and I got there by trying two. A secret alcove (two brick cells on `Ground` left off `Walls`) hid a coin, and a planter (the flower at column 20, row 12, marked `wall`) blocked the path. Playtesting showed both were confusing: the alcove was too tight to enter, and the planter looked exactly like the flowers you can collect, so it felt like a bug. I made the bricks solid again and turned the planter into a normal flower. Even with no mismatch left, the separate `Walls` layer still matters: if the game decided "is this a wall?" from the drawn tile, every flower would block or none would, a brick doorway would be impossible, and redrawing a tile in Pixelorama would silently change the gameplay. The water (value 2) is also a rule with no tile of its own: the game tints it.

## 4. Your own addition

I added two things, both placed in LDtk. First, a second value on the
`Walls` IntGrid layer, `2 = water`, painted as two ponds (38 cells). The
game reads it into `lv.water`, tints those cells blue and moves the player at 40% speed in them, dashes included. Second, a new `Flower` entity that shows the flower tile in LDtk; the game reads every `Flower`, draws it with the tile rectangle LDtk stores for it (`__tile`), and collects it like a coin, with its own counter. The end screen needs every coin and flower.

Nothing about them is in the code except the names `water` (value 2) and
`Flower`. A loader test (see the AI disclosure) showed it: in a copy of
`level.ldtk` the left pond was removed, a new one was painted along the
bottom street and a flower was moved one cell diagonally; the loader then reported 19 water cells instead of 38, no water at the old pond, and the flower at its new cell.

## 5. Your Main Quest

For my Main Quest, I am building a top-down roguelike with combat and collectibles to clear each level. I don't think I'll use LDtk but I'll definitely give it a try to test out how levels could look.

## AI disclosure

Which tools did you use (if any), and for what? "None" is a valid answer.
Disclosure is never penalized.

| tool / model | what you used it for |
|---|---|
| Claude Code (Claude Opus 5.5) | Generated the placeholder 4-tile tileset (`tiles.png`, and as a layer in `tiles.pxo`) that I then recoloured and edited; exported my `tiles.pxo` to `tiles.png` |
| Claude Code (Claude Opus 5.5) | Generated the LDtk project setup (layers, entities, tileset); later moved a coin and edited walls in it |
| Claude Code (Claude Opus 5.5) | Wrote the code for TODOs 3–8, the Tab/R alternative keys, the end screen when all coins are collected, and the dash |
| Claude Code (Claude Opus 5.5) | TODO 9: added the `water` value (2) on `Walls` and a `Flower` entity in `level.ldtk`, painted two ponds and placed the flowers, and wrote the code that slows the player in water and collects flowers |