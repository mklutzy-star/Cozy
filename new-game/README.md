# New Game (placeholder name)

An open-world detective game for Android tablets, made in Godot 4.8. So far there is one island, a walled harbour town made mostly of plain blocks, a furnished church with its four houses, a guildhall, an inn and a watch house, the capital's castle, the detective's own house, a detective to explore them with, and magic that the player makes from eight elements and fifteen symbols.

To play, import `project.godot` from this folder in the Godot 4.8 Android editor, then press Play. The game opens with a menu that shows the church. Tap Play there, and a bar fills while the island and the town load.

| Control | Touch | Keyboard and mouse |
|---|---|---|
| Walk | Left side of the screen; push further to run | WASD or arrow keys, Shift to walk slowly |
| Look around | Drag on the right side | Drag |
| Zoom | Pinch on the right side | Mouse wheel |
| Hold an item | Tap its slot at the bottom | Click |
| Pick up, draw, pour, put down | Round buttons on the right | Click |
| Climb a stalk | Walk into it. Let go and Down are round buttons | W, then the buttons |
| Put any item down | Drag it out of its slot | Drag |

To make a spell, take the book, quill and ink from the market table, hold the quill or the book, and press Draw. Drag elements from the left page to the middle of the right one, and symbols anywhere round them, or tap them. The side they are on is the direction, with ahead at the top. Inside the ring they work as the spell leaves the hand, and outside it once it has landed. The words at the top say what the page would do. Done puts it on your hotbar. Hold it, point the crosshair, press and hold Cast to see where it will go, and let go to cast. Slide to Cancel to stop. The page stays in the book, so it can be cast again and again.

To open or close a door or window, stand close, point the crosshair at it and tap Open or Close. Furniture works the same way: the button says Sit, Lie down, Light, Read, Take or whatever the thing is for. Walk off, or tap Get up, to stand again.

To put a page together with taps, or to get a ready page or any item for testing, tap Debug at the top left.

## Changing things

- The island's shape is in `island/island_builder.gd`. After changing it, open `tools/rebuild_island.gd` and choose File > Run.
- The detective's model is `character/source/detective.glb`, made from a drawing by Jullien's friend. After changing it, run `tools/rebuild_detective.gd` the same way. `character/source/detective.py` models it in Blender.
- The town is built from `town/town-plan.json` by `town/town_builder.gd`. After changing the plan, run `tools/rebuild_town.gd`, then `tools/rebuild_island.gd` so that the streets on the ground match. Place names are stand-ins.
- The furniture is listed in `town/church-grounds/interiors/furnishings.json`: what each piece is, where it stands, what is written about it and who uses it. To move or cut one, change its line there.
- These rebuilds replace the saved `.scn` file, so add new places and objects to `main.tscn` instead.
- The menu is `menu/menu.tscn`, and the game itself is `main.tscn`. To go straight into the game, open `main.tscn` and choose Run Current Scene. The church on the menu is a picture, `menu/church.jpg`. After the church has changed, open `tools/take_menu_picture.tscn` and run that scene alone to take it again.
- The letters in the book are IM FELL DW Pica by Igino Marini, free to use and share. Its licence is in `magic/book/OFL.txt`.
- Research and its sources are in `docs/research/`.
