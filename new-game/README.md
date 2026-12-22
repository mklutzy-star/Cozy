# New Game (placeholder name)

An open-world detective game for Android tablets, made in Godot 4.8. So far there is one island, a walled harbour town made of plain blocks, and a detective to explore them with.

To play, import `project.godot` from this folder in the Godot 4.8 Android editor, then press Play.

| Control | Touch | Keyboard and mouse |
|---|---|---|
| Walk | Left side of the screen; push further to run | WASD or arrow keys, Shift to walk slowly |
| Look around | Drag on the right side | Drag |
| Zoom | Pinch on the right side | Mouse wheel |

## Changing things

- The island's shape is in `island/island_builder.gd`. After changing it, open `tools/rebuild_island.gd` and choose File > Run.
- The detective's look is in `character/detective_builder.gd`, rebuilt the same way with `tools/rebuild_detective.gd`.
- The town is built from `town/town-plan.json` by `town/town_builder.gd`. After changing the plan, run `tools/rebuild_town.gd`, then `tools/rebuild_island.gd` so that the streets on the ground match. Place names are stand-ins.
- These rebuilds replace the saved `.scn` file, so add new places and objects to `main.tscn` instead.
- Research and its sources are in `docs/research/`.
