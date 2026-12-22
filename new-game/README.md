# New Game (placeholder name)

An open-world detective game for Android tablets, made in Godot 4.8. So far there is one island, a walled harbour town made mostly of plain blocks, a furnished church with its four houses, a guildhall, an inn and a watch house, the capital's castle, the detective's own house, a detective to explore them with, and two spells to draw for each of seven elements.

To play, import `project.godot` from this folder in the Godot 4.8 Android editor, then press Play.

| Control | Touch | Keyboard and mouse |
|---|---|---|
| Walk | Left side of the screen; push further to run | WASD or arrow keys, Shift to walk slowly |
| Look around | Drag on the right side | Drag |
| Zoom | Pinch on the right side | Mouse wheel |
| Hold an item | Tap its slot at the bottom | Click |
| Pick up, draw, pour, put down | Round buttons on the right | Click |
| Climb a beanstalk | Walk into it. Let go and Down are round buttons | W, then the buttons |
| Put any item down | Drag it out of its slot | Drag |

To cast a spell, take the book, quill, ink and paper from the market table, hold the quill or the book, and press Draw. The book opens, and you draw on the right page. Tap a mark on its left edge to see that element's spells, and tap a spell to trace it. The red ribbon on the top corner turns to the symbols, which change what a mark does. Tap one, or drag it anywhere on the page. The round grip beside it moves it. Draw the mark in the middle and the symbols where you put them, and close the ring last. The page flies to your hotbar as a spell. Hold it, point the crosshair, press and hold Cast to aim, and let go to cast. Slide to Cancel to keep it.

To open or close a door or window, stand close, point the crosshair at it and tap Open or Close. Furniture works the same way: the button says Sit, Lie down, Light, Read, Take or whatever the thing is for. Walk off, or tap Get up, to stand again.

To get any item or a ready-drawn spell for testing, tap Debug at the top left.

## Changing things

- The island's shape is in `island/island_builder.gd`. After changing it, open `tools/rebuild_island.gd` and choose File > Run.
- The detective's model is `character/source/detective.glb`, made from a drawing by Jullien's friend. After changing it, run `tools/rebuild_detective.gd` the same way. `character/source/detective.py` models it in Blender.
- The town is built from `town/town-plan.json` by `town/town_builder.gd`. After changing the plan, run `tools/rebuild_town.gd`, then `tools/rebuild_island.gd` so that the streets on the ground match. Place names are stand-ins.
- The furniture is listed in `town/church-grounds/interiors/furnishings.json`: what each piece is, where it stands, what is written about it and who uses it. To move or cut one, change its line there.
- These rebuilds replace the saved `.scn` file, so add new places and objects to `main.tscn` instead.
- The letters in the book are IM FELL DW Pica by Igino Marini, free to use and share. Its licence is in `magic/book/OFL.txt`.
- Research and its sources are in `docs/research/`.
