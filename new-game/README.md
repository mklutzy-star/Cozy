# New Game (placeholder name)

An open-world detective game for Android tablets, made in Godot 4.8. So far there is one island, a walled harbour town made mostly of plain blocks, a furnished church with its four houses, a guildhall, an inn and a watch house, the capital's castle, the detective's own house, and a detective to explore them with.

To play, import `project.godot` from this folder in the Godot 4.8 Android editor, then press Play. The game opens with a menu that shows the church. Tap Play there, and a bar fills while the island and the town load.

| Control | Touch | Keyboard and mouse |
|---|---|---|
| Walk | Left side of the screen; push further to run | WASD or arrow keys, Shift to walk slowly |
| Look around | Drag on the right side | Drag |
| Zoom | Pinch on the right side | Mouse wheel |
| Hold an item | Tap its slot at the bottom | Click |
| Pick up, open, pour, put down | Round buttons on the right | Click |
| Put any item down | Drag it out of its slot | Drag |

To open or close a door or window, stand close, point the crosshair at it and tap Open or Close. Furniture works the same way: the button says Sit, Lie down, Light, Read, Take or whatever the thing is for. Walk off, or tap Get up, to stand again.

To get any item for testing, tap Debug at the top left.

## Changing things

- The island's shape is in `island/island_builder.gd`. After changing it, open `tools/rebuild_island.gd` and choose File > Run.
- The detective's model is `character/source/detective.glb`, made from a drawing by Jullien's friend. After changing it, run `tools/rebuild_detective.gd` the same way. `character/source/detective.py` models it in Blender.
- The town is built from `town/town-plan.json` by `town/town_builder.gd`. After changing the plan, run `tools/rebuild_town.gd`, then `tools/rebuild_island.gd` so that the streets on the ground match. Place names are stand-ins.
- The furniture is listed in `town/church-grounds/interiors/furnishings.json`: what each piece is, where it stands, what is written about it and who uses it. To move or cut one, change its line there.
- These rebuilds replace the saved `.scn` file, so add new places and objects to `main.tscn` instead.
- The menu is `menu/menu.tscn`, and the game itself is `main.tscn`. To go straight into the game, open `main.tscn` and choose Run Current Scene. The church on the menu is a picture, `menu/church.jpg`. After the church has changed, open `tools/take_menu_picture.tscn` and run that scene alone to take it again.
- Effects are made of squares, by the kit in `flecks/`. What there is to play is in `flecks/fleck_recipes.gd`, and the words of a recipe are explained at its top.
- Everything needs tags for what it is made of, and whatever acts on things looks only at those. The words are in `matter/tags.json`. After a finished building has changed, `tools/tag_buildings.gd` has to run again. Its first lines say how. "Tags" in `STATUS.md` says where each kind of thing has its own.
- The letters in the book are IM FELL DW Pica by Igino Marini, free to use and share. Its licence is in `book/OFL.txt`.
- Research and its sources are in `docs/research/`.
