# New Game (placeholder name)

An open-world detective game for Android tablets, made in Godot 4.8. So far there is one island, a walled harbour town made mostly of plain blocks, a finished church and its houses, the capital's castle, the detective's own house, a detective to explore them with, and two spells to draw for each of seven elements.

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

To cast a spell, take the quill, ink and paper from the market table, hold the quill, and press Draw. Tap an element to see its spells, and tap a spell to see its drawing on the paper. Draw the mark in the middle, then the small sign if it has one, then the ring around them. The drawn spell goes on your hotbar. Hold it, point the crosshair, press and hold Cast to aim, and let go to cast. Slide to Cancel to keep it.

To open or close a door or window, stand close, point the crosshair at it and tap Open or Close.

To get any item or a ready-drawn spell for testing, tap Debug at the top left.

## Changing things

- The island's shape is in `island/island_builder.gd`. After changing it, open `tools/rebuild_island.gd` and choose File > Run.
- The detective's look is in `character/detective_builder.gd`, rebuilt the same way with `tools/rebuild_detective.gd`.
- The town is built from `town/town-plan.json` by `town/town_builder.gd`. After changing the plan, run `tools/rebuild_town.gd`, then `tools/rebuild_island.gd` so that the streets on the ground match. Place names are stand-ins.
- These rebuilds replace the saved `.scn` file, so add new places and objects to `main.tscn` instead.
- Research and its sources are in `docs/research/`.
