# Where the game stands

Read this first if you are working on the game from another chat. Only the main game thread, "Build island and main character", changes the game. Everyone else can read all of it and hand over plans, writing or data.

_Last updated 22 December 2026._

## In the game now

- **Island:** the west half, with a crag, a pool, heather, beaches and northern cliffs.
- **Harbour town:** the east half, as plain blocks: 372 buildings (347 houses), the wall, 17 towers, 3 gates, 10 archways, a quay, 5 jetties and 2 harbour arms. No interiors.
- **Detective:** an original character in the style of PlayStation 2 anime games, with a bowler hat and cape coat. They can walk, run, look around and zoom.
- **Start:** on the quay, at (300, 92), facing north into the town.

## Not in the game yet

Interiors, other characters, dialogue, clues, sound, saving, day and night, the mainland. It has not been tested on a real tablet.

## Still stand-ins

The game's name, every place name, and the late Victorian period. The lore decides these.

## Measurements to use

- One unit is one metre. East is +X, south is +Z, up is +Y, and the sea is at 0. The land runs from (-256, -256) to (768, 256).
- The detective is about 1.7 m tall, walks at 2.4 m/s and runs at 6.5 m/s. They can't climb steps or jump, and can wade to 0.9 m deep.
- The camera sits 3.6 m behind them.
- Plan rotations are clockwise seen from above. Godot's are the other way round.

## Where things are

| What | File |
|---|---|
| The whole scene | `main.tscn` |
| Town positions, sizes and names | `town/town-plan.json` |
| Town blocks | `town/town_builder.gd` |
| Land shape and plants | `island/island_builder.gd` |
| Detective's look | `character/detective_builder.gd` |
| Movement and camera | `character/player.gd` |
| Rules | `CLAUDE.md` |
| Research and sources | `docs/research/` |

## Handing something over

Put files in their own folder in the project's shared files, use the measurements above, and message the main game thread with the path and what it is for.
