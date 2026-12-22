# Where the game stands

Read this first if you are working on the game from another chat. Only the main game thread, "Build island and main character", changes the game. Everyone else can read all of it and hand over plans, writing or data.

_Last updated 22 December 2026._

## In the game now

- **Island:** the west half, with a crag, a pool, heather, beaches and northern cliffs.
- **Harbour town:** the east half, as plain blocks: 368 buildings (346 houses), the wall, 17 towers, 3 gates, 10 archways, a quay, 5 jetties and 2 harbour arms. No interiors in the plain blocks.
- **Church grounds:** a finished, textured church, nuns' house, maids' house, priest's house and orphanage at (252, -129), with empty rooms and attics to walk through. The church tower can be climbed to the belfry, and its clock on the south side really runs (`tower_clock.gd`; set `hours` once the game has its own time).
- **Castle:** the capital's castle on Castle Hill at (432, -109), textured. The outer walls are hollow, with a passage inside, six round towers to climb and a wall walk on top. The buildings are outsides only with shut doors: wall and towers, gatehouse, capital's office, council hall, soldiers' quarters, officers' quarters and a training yard.
- **Detective's house:** building 279 on the High Street at (397, 5), textured, with rooms on four levels to walk through and no furniture.
- **Doors and windows:** in the detective's house, the church grounds and the castle's walls and gate, 206 parts open and close with the Take button, which then says Open or Close. Their glass is see-through. Doors start shut, except the church's big doors and the castle gate. The castle's five buildings and the plain blocks have no rooms, so theirs stay shut. New models list their openings in a glTF note (see `town/doors_and_windows.gd`).
- **Fire:** burns wood, paper, thread and grass and spreads to what is beside it. Water puts it out. Light wind feeds it, hard wind blows small flames out and drives big ones along. Burnt market goods come back once the detective is 40 m away.
- **Detective:** an original character in the style of PlayStation 2 anime games, with a bowler hat and cape coat. They can walk, run, look around and zoom.
- **Magic:** seven spells drawn on paper with a quill: Kindle (fire), Fill (water), Mend (earth), Sweep (wind), Keep company (spirit), Threshold (barrier) and Quicken (nature). They work on anything, and what happens depends on what it is made of. Signs drawn round the mark change the spell: Fire bolt, Water bolt, Gust, Open wall, Pillar and Updraft. A drawn spell is kept as an item until it is cast. Each burns its paper differently. The last three keep their paper while they last.
- **Crosshair:** in the middle of the screen. It names and outlines what Take would pick up (within 2.5 m) or what a held spell would act on (within 8 m). Holding Cast aims, letting go casts.
- **Debug menu:** a Debug button at the top left gives any item or ready-drawn spell, sorted by kind. It is for testing and is left out of release builds. New items need adding to the list in `debug/debug_menu.gd`.
- **Items:** a writing table in the market with the quill, ink, paper, one helper item for each spell, a broken jug and a candle. 8 hotbar slots and 24 in the bag.
- **Physics:** Jolt moves things. Our own rules add fire, wind, floating and wetting, and our own water engine makes water flow, splash, pool and soak away.
- **Start:** in the market, at (290, -12), facing north to the table.

## Not in the game yet

From the free-magic design: three spell sizes, mixing marks, rings inside rings, the other signs, dangers, and people who chase. Also furniture, rooms in the ordinary houses, other characters, dialogue, clues, sound, saving, day and night, the mainland. It has not been tested on a real tablet.

## Still stand-ins

The game's name, every place name, the name "waking ink", and the late Victorian period. The lore decides these.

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
| Movement | `character/player.gd` |
| Camera, and how it copes with tight rooms | `character/follow_camera.gd` |
| Matching a new shape to a wall or floor | `matter/surface.gd` |
| Picking up, pouring, putting down | `character/hands.gd` |
| Every item's weight, shape and use | `items/items.gd` |
| What is on the market table | `market/market.gd` |
| What the crosshair is on | `character/aim.gd`, `ui/crosshair.gd` |
| Spells: names, targets, effects | `magic/spell_book.gd`, `magic/spell_effects.gd` |
| Signs: reading them, what they do | `magic/sign_reader.gd`, `magic/bolt.gd`, `magic/opening.gd`, `magic/updraft.gd`, `magic/mound.gd` |
| Fire on a surface | `matter/blaze.gd` |
| Fire, wind and wetting rules | `matter/matter.gd` |
| Water engine | `matter/water.gd` |
| Hotbar, bag and buttons | `ui/hud.gd` |
| Church grounds model | `town/church-grounds/` |
| Detective's house model | `town/detectives-house/` |
| Doors, windows and glass | `town/doors_and_windows.gd`, `town/glass.gdshader` |
| Castle model, which shares the church's textures | `town/castle/` |
| Rules | `CLAUDE.md` |
| Research and sources | `docs/research/` |

## Handing something over

Put files in their own folder in the project's shared files, use the measurements above, and message the main game thread with the path and what it is for.
