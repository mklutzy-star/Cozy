# Where the game stands

Read this first if you are working on the game from another chat. Only the main game thread, "Build island and main character", changes the game. Everyone else can read all of it and hand over plans, writing or data.

_Last updated 24 December 2026._

## In the game now

- **Menu and loading screen:** the game opens with the church, seen from the street below its lychgate, and a Play button. The view drifts, rooks fly round the spire and the lantern flickers. After Play a bar with a percentage fills through three steps, each with its words: loading the island and the town, setting out the town, getting the effects ready. Then the church fades into the game. The church is a picture taken in the game, so retake it when the church changes (`tools/take_menu_picture.tscn`). The menu's two scripts must not name anything of the game, or the menu would have to wait for the game before it could be shown.
- **Island:** the west half, with a crag, a pool, heather, beaches and northern cliffs.
- **Harbour town:** the east half. Of its 379 buildings, 358 are still plain blocks (342 of them houses) without rooms. The wall, 17 towers, 3 gates, 10 archways, a quay, 5 jetties and 2 harbour arms are plain too.
- **Church grounds:** a finished, textured church, nuns' house, maids' house, priest's house and orphanage at (252, -129), furnished from the ground floor to the attics. The church tower can be climbed to the belfry, and its clock on the south side really runs (`tower_clock.gd`; set `hours` once the game has its own time).
- **Castle:** the capital's castle on Castle Hill at (432, -109), textured and furnished. The outer walls are hollow, with a passage inside, six round towers to climb and a wall walk on top. The gatehouse, the capital's office, the council hall, the soldiers' quarters and the officers' quarters have 44 rooms between them, with stairs, doors, windows and fireplaces. The training yard has places for parade, bayonet drill, archery, a field gun, a vaulting horse and a rifle, and there is gear, washing, plants and lookouts' things in the passages, on the wall walk and on the walls' faces.
- **Guildhall, inn and watch house:** on and near the market, at (250.5, -43), (320, 4.5) and (314, -61). Textured, with rooms, stairs and fireplaces. The inn is furnished from the yard to the attic, the other two aren't yet. The guildhall has a goods hoist from the market floor up to the guilds' hall, the inn a hidden way behind a panel that slides, and the watch house a listening closet between two cells.
- **Draper, goldsmith, apothecary and bakery:** the houses 17 to 20 on the north side of the market, at (289, -61), (299, -62), (323, -52) and (333, -44). Textured, with rooms, stairs and fireplaces but no furniture yet. The draper has a loft where cloth is judged by daylight, the goldsmith a strongroom that is reached only through a great chest, the apothecary a herb garden on the roof, and the bakery a wall of loaf doors that drop as shelves. Who lives there is the town thread's choice and easy to change.
- **Harbour office, great warehouse and fish hall:** the buildings 6, 7 and 8 on The Quay, at (337, 81.5), (236, 76.5) and (261, 80.5). Textured, with rooms and stairs but no furniture yet. The harbour office has a look-out on its roof whose windows sink into the wall, and a winch in there raises the time ball and lets it drop. The great warehouse has a hoist with a wheel that men walked in, and a vault where the head of one great cask is a door to a hidden stair. In the fish hall one rope works all the slats in the roof.
- **The market:** 23 stalls with goods, the stone cross with its bell, a giant glove on its pole, two carts and a hay cart, braziers, a notice board, old stocks and lines of flags. 30 pigeons eat on the square and fly up when somebody runs at them. A kite, the bird, circles above and takes a pie now and then.
  - **Its hours:** the stalls open and shut by the routine: all 23 on Saturday, 8 on weekdays, none on Sunday. The game has no time of day yet, so it is always Saturday, 11:00. Once it has one, set `hours` and `day` on `MarketDay`, every frame if you like.
  - **For the people, later:** `MarketDay.spot("stall_bread", 0)` says where somebody stands and which way they look, with the numbers of the routines. There are 151 such places.
  - **Not yet:** nobody sells or buys. Goods can't be picked up one by one, and nothing there burns down. Plan: `town-plan/market-day/market-plan.png` in the shared folder.
- **Furniture:** 2,538 pieces: 824 in the church and its four houses, 1,154 in the castle, its yards and its walls, and 560 in the inn. The Take button uses 2,526 of them (the rest are chains) and says how: Sit, Lie down, Kneel, Open, Light, Put out, Read, Look, Play, Ring, or a word of its own such as Knead or Pump. Small things can be taken, and keep their look in the bag and in the hand. Four in the inn lie in a desk or a box, and are found only while that is open (`inside` in `furnishings.json`). What is burnt stays gone until the game starts again. Fire lights every lamp, stove and grate, water and frost put them out, and wind blows out bare candles. Nothing stands in a path (rule 15): on 23 December the interiors thread moved 17 pieces, and the nuns' stairs and the priest's study can be walked into again.
- **Daily routines:** 162 people have a day written down, in the three files `furnishings.json` under `days`: 50 of the church grounds, 69 of the castle and 44 of the inn. The capital's secretary is in the last two. `weekday` is for every day that somebody has no day of its own for. Nobody walks them yet, because there are no other characters and no time of day.
- **Detective's house:** building 279 on the High Street at (397, 5), textured, with rooms on four levels to walk through and no furniture.
- **Doors and windows:** in the detective's house, the church grounds, the guildhall, the inn, the watch house, the houses 17 to 20, the three buildings on the quay and the castle, 931 parts open and close with the Take button, which then says Open or Close. Most swing. Some slide, lift, drop as a counter or turn on a pin. Their glass is see-through. Doors start shut, except the church's big doors and the castle gate. The plain blocks have no rooms, so theirs stay shut. New models list their openings in a glTF note (see `town/doors_and_windows.gd`).
- **Fire:** burns wood, paper, thread and grass and spreads to what is beside it. Water puts it out. Wind blows bare candles out. Burnt market goods come back once the detective is 40 m away. Anything lost at sea washes up where it came from.
- **Detective:** from a drawing by Jullien's friend. They wear a tilted top hat with a teal bow and lace ribbon over one eye, ash-green hair in a low knot, a navy coat with teal cord and a patterned hem, a lace jabot with a blue brooch, and tall boots. The coat's length, the boots and the back were guessed, because the drawing stops at the waist. They can walk, run, look around and zoom. The earlier look, with a bowler hat and cape, is kept in the shared folder under `new-game/old-detective/`.
- **Weapons:** eight, each modelled on a real one that somebody could have had in the 1890s, bought, issued or down from the wall: an infantry officer's sword, a Highland claymore, a flanged mace, a Sheffield bowie knife as the dagger, a ship's boarding pike as the spear, a yew longbow, a sporting crossbow and a Webley revolver. Where each comes from is in `docs/research/weapons.md`.
  - **Where they are:** on a rack beside the market table, at (294.4, -15.9), with a straw man at (285.4, -16) and an archery target at (295, -27) to try them on. The market is laid out round those three and the lane from the rack to the target. If one has to move, move it and not a stall, because the routines go by the stalls. All of it comes back once the detective is 40 m away. The debug menu has them too.
  - **How to fight:** with a weapon in the hand the button says Attack or Shoot. A tap is a blow, and more taps make a string of three (four with the dagger), each with a movement of its own. Held down it charges, the ring round the crosshair fills, and when it is let go comes the strong one: a lunge, a whirl, a slam, a pounce, a drive or an aimed shot. They turn and step to what the crosshair is on, or to the nearest thing ahead, and bend down for what is low.
  - **What a hit does** goes by tags. Straw, splinters, sparks or crumbs fly off, clay and glass break, windows too, loose things fly, and what stands fast sways. Walls, doors and furniture stop a blade. A slam shakes everything near it. Arrows and bolts stick in what is soft enough, and break on stone and iron. The gun holds six and is then loaded again. Arrows and bullets never run out.
  - **Nothing has health yet,** because there is nobody to fight.
- **Magic: none for now.** Jullien asked on 23 December to take the old magic out: "remove everything related the old magic system it is getting a rework. put the book keep it, it will be used". The marks and lines, the seven elements, the mixes and reactions, the quill, ink, paper and slip, the locket and the thread are all gone. The new one is being worked out in the magic thread and isn't in the game. A copy of the old one is in the shared folder, `magic-system/old-magic/`. The last commit with it is `d87d250`.
- **Effects:** in the pixel style that Jullien chose. Everything is made of squares on one grid of 4 cm, drawn anew twelve times a second, in four flat tones. The kit in `flecks/` is the magic thread's. The recipes of the spells went with the old magic; fire, splashes, breaking glass, clods and dust stayed, and the weapons have added what flies off when something is hit.
- **Crosshair:** in the middle of the screen. It names and outlines what Take would pick up (within 2.5 m).
- **The book:** it lies on the market table. Hold it and tap Open: the detective holds it in the left hand, the camera looks over their shoulder, and it covers the screen. It has 48 leaves of old paper with page numbers and nothing else on them, and they turn. It waits for the new magic.
- **Fire baskets:** 15 iron baskets on posts round the market square and down Harbour Hill, less than ten metres apart. They can be lit, put out and blown out, and come back once nobody is looking.
- **Roofs** are solid.
- **Debug menu:** a Debug button at the top left. It gives any item, sorted by kind. It is for testing and is left out of release builds. New items need adding to the list in `debug/debug_menu.gd`.
- **Items:** a table in the market with the book, a plant, a jug, a candle and a lantern, with a pail, a besom and a chair beside it, and the rack of weapons. 8 hotbar slots and 24 in the bag.
- **Physics:** Jolt moves things. Our own rules add fire, wind, floating and wetting, and our own water engine makes water flow, splash, pool and soak away.
- **Tags:** everything says in words what it is made of, what state it is in and what is special about it (rule 14). Whatever acts on things looks at those words and never at a thing's name. "Tags" below has all of them.
- **Start:** after the menu, in the market, at (290, -12), facing north to the table.

## Tags

Every word is in `matter/tags.json`, with what it means and its numbers: how heavy, how long it burns, how tall the flame, what flies off when it is hit, and if it is hard, brittle or gives way. A word that isn't there is a mistake, and the test finds it.

- **Made of:** wood, iron, brass, stone, clay, glass, cloth, leather, paper, straw, plant, soil, water, ice, tallow, feather, powder, coal, bone, spirits. The first word is what a thing mostly is, and it weighs and burns like that.
- **State,** which only the game changes: wet, burning, hot, frozen.
- **Special:** cracked, opens, machine, food, hidden, living. `living` is for bodies. It wasn't in the list that Jullien saw. `charged` and `heap` went with the old magic.

| What | Where its tags are |
|---|---|
| Items | `tags` in `items/items.gd` |
| Furniture | `tags` of each model in `furnishings.json`. They have taken the place of `stuff` |
| Finished buildings | By the paint on each face. `matter/tags.json` says under `paints` what each paint means. **After a building has changed, run `tools/tag_buildings.gd`.** Its first lines say how |
| Plain blocks of the town | `town/town_builder.gd` |
| The market | `tags` of each part, and of each solid piece, in `market/day/market_day.json` |
| Trees and boulders | `island/island.gd` |

In code, `Matter.current.tags_on(hit)` gives the tags of whatever a ray has hit, and `thing.tags()` those of a loose thing, both with the state it is in now. Never ask for a name.

## Not in the game yet

The new magic, furniture in the guildhall, the watch house, the houses 17 to 20, the three buildings on the quay and the detective's house, rooms in the ordinary houses, other characters, anybody to fight, dialogue, clues, sound, saving where the detective is and what they carry, a Continue button and settings on the menu, day and night, the mainland. It has not been tested on a real tablet.

## Still stand-ins

The game's name, every place name, and the late Victorian period (the 1890s). The lore decides these. The menu writes the game's name at the top left once the project's name is no longer "New Game".

## Measurements to use

- One unit is one metre. East is +X, south is +Z, up is +Y, and the sea is at 0. The land runs from (-256, -256) to (768, 256).
- The detective is about 1.7 m tall, walks at 2.4 m/s and runs at 6.5 m/s. They can't climb steps or jump, and can wade to 0.9 m deep.
- The camera sits 3.6 m behind them, and closer in a small room. Shut doors, windows (also open ones) and glass that never opens keep it in the room. It finds that glass by itself, in the parts of a building that end in `_glass`. Beams, posts and rails right in front of it melt away. Their paints are in `THIN` in `church_grounds.gd`.
- Plan rotations are clockwise seen from above. Godot's are the other way round.

## Where things are

| What | File |
|---|---|
| The menu and the loading screen, which the game starts with | `menu/menu.tscn`, `menu/menu.gd`, `menu/menu_view.gd` |
| The church on the menu, and how to take that picture again | `menu/church.jpg`, `tools/take_menu_picture.tscn` |
| The whole game, which the menu loads | `main.tscn` |
| Town positions, sizes and names | `town/town-plan.json` |
| Town blocks | `town/town_builder.gd` |
| Land shape and plants | `island/island_builder.gd` |
| Detective's look | `character/source/`, `character/detective_builder.gd`, `character/character.gdshader` |
| How the detective stands and moves their arms | `character/detective_model.gd` |
| Movement | `character/player.gd` |
| Camera, and how it copes with tight rooms | `character/follow_camera.gd` |
| Picking up, pouring, putting down | `character/hands.gd` |
| Every item's weight, shape and use | `items/items.gd` |
| What is on the market table and on the rack of weapons, and where the fire baskets are | `market/market.gd` |
| The stalls, the cross and everything else on the square, and their hours | `market/day/market_day.gd`, `market_day.json`, `market_day.glb` |
| The pigeons and the kite | `market/day/market_birds.gd` |
| What each weapon can do, pose by pose | `weapons/weapons.gd`, `weapons/fight_pose.gd`, `weapons/fight_move.gd` |
| Pressing, holding, aiming and the strings of blows | `weapons/fighter.gd` |
| How the body stands and both hands stay on a weapon | `weapons/bearing.gd`, `character/limbs.gd` |
| What a blow and a shot do to what they meet | `weapons/blow.gd`, `weapons/shot.gd`, `knock` in `matter/thing.gd` |
| The streak behind a blade, bowstrings and other moving parts | `weapons/swoosh.gd`, `weapons/weapon_in_hand.gd` |
| The models of the weapons, and how to make them again | `weapons/weapons.glb`, `weapons/source/make_weapons.py` |
| What the crosshair is on | `character/aim.gd`, `ui/crosshair.gd` |
| Every tag, and what each paint on a building means | `matter/tags.json`, `matter/tags.gd` |
| The tags of the finished buildings, and how to make them again | `town/building_tags.json`, `town/building_tags.gd`, `tools/tag_buildings.gd` |
| The book: cover, leaves, how they turn, how it is held | `book/open_book.gd`, `book_leaf.gd`, `page_turn.gd`, `book_in_hand.gd` |
| Its letters, paper and other pictures | `book/book_print.gd`, `book/` |
| The squares that every effect is made of. The kit is the magic thread's | `flecks/` |
| Items for testing | `debug/debug_menu.gd` |
| Tests | `tests/` |
| Smoke, embers and flat shapes | `matter/shapes.gd`, `flecks/fx.gdshaderinc` |
| Getting every effect ready at the start | `flecks/warm_up.gd` |
| Fire on a surface | `matter/blaze.gd`, `matter/flame.gd` |
| Fire, wind and wetting rules | `matter/matter.gd` |
| Water engine | `matter/water.gd` |
| Hotbar, bag and buttons | `ui/hud.gd` |
| Church grounds model | `town/church-grounds/` |
| Furniture: every piece, its words, who uses it and when | `furnishings.json` in `town/church-grounds/interiors/`, `town/castle/interiors/` and `town/market-buildings/interiors/`. The first also has the models of all three |
| How furniture is drawn, lit, used and shared | `town/church-grounds/interiors/furnishings.gd` |
| Guildhall, inn, watch house, draper, goldsmith, apothecary and bakery models | `town/market-buildings/` |
| Harbour office, great warehouse and fish hall models | `town/harbour-buildings/` |
| Detective's house model | `town/detectives-house/` |
| Doors, windows and glass | `town/doors_and_windows.gd`, `town/glass.gdshader` |
| How a building's shadow and its far rooms are drawn in one go | `town/in_one.gd` |
| What stands behind a wall, and so isn't drawn | `town/behind_walls.gd`, and `town/town.gd` for the plain blocks |
| Castle model, which shares the church's textures | `town/castle/` |
| Rules | `CLAUDE.md` |
| Research and sources | `docs/research/` |

## Tests

Run them from the `new-game` folder with Godot 4.8. Each says how many checks failed.

- `godot --headless --fixed-fps 60 --path . -s tests/test_world.gd`: walking, the bag, the book, doors, windows, furniture, the camera indoors, fire, water, mud and wind, in the real town. `-- fire water` runs only those parts.
- `godot --headless --fixed-fps 60 --path . -s tests/test_weapons.gd`: every move of all eight weapons, the button, what a blow does out of doors and indoors, where shots go, and the rack on the market. `-- shots market` runs only those parts.
- `godot --headless --fixed-fps 60 --path . -s tests/test_market.gd`: what is out at which hour, that there is room at every place and nothing stands in anything else, arrows in stalls, the pigeons and the kite.
- `godot --headless --fixed-fps 60 --path . -s tests/test_tags.gd`: everything has tags, and only words that there are. It reads all items, furniture and buildings, sends a ray to each solid shape in the town, and looks for code that asks for a name.
- `godot --headless --path . -s flecks/check_flecks.gd`: plays every effect of the kit once.
- `godot --headless --path . -s tests/test_menu.gd`: starts the game as a player does, through the menu, a touch on Play and the bar.

The tests in the town share `tests/in_town.gd`, which opens `main.tscn` itself and never sees the menu.

The main game thread makes no films of the game, neither to check its work nor to show it (rule 13). The tests stand in for them.

Take a thing out of the world with `Matter.current.remove(thing)`, never with `queue_free()`. Godot can crash when something that Jolt still touches is freed.

## Handing something over

Put files in their own folder in the project's shared files, use the measurements above, and message the main game thread with the path and what it is for.

A new building costs the tablet one draw for each paint on it, and one more for each paint on its doors and windows. Shadows no longer count, because `town/in_one.gd` casts them in one go. So use as few paints as the look allows. What stands behind a wall, a floor or a roof of a finished building or behind a plain block isn't drawn, and `town/behind_walls.gd` sees to that by itself. Glass, doors and the paints in `THIN` hide nothing. To try the game with everything drawn, take the lines with `BehindWalls.fit` out of `church_grounds.gd` and `town.gd`.

The model of a building: set `meshes/force_disable_compression=true` in its `.import` file. Otherwise Godot rounds off where the corners are, and tiny dots of daylight show where two walls meet. The church grounds, the castle's outer walls and towers and the detective's house can show a few of these dots even so, because some of their walls don't meet in the model itself. The castle's five buildings, the seven round the market and the three on the quay are made without such gaps.

Pictures for a model: set `mipmaps/generate=true` and `detect_3d/compress_to=0` in the `.import` file. Otherwise Godot's editor recompresses them the first time it draws them, which tints the greys.
