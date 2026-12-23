# Where the game stands

Read this first if you are working on the game from another chat. Only the main game thread, "Build island and main character", changes the game. Everyone else can read all of it and hand over plans, writing or data.

_Last updated 23 December 2026._

## In the game now

- **Menu and loading screen:** the game opens with the church, seen from the street below its lychgate, and a Play button. The view drifts, rooks fly round the spire and the lantern flickers. After Play a bar with a percentage fills through three steps, each with its words: loading the island and the town, setting out the town, getting the magic ready. Then the church fades into the game. The church is a picture taken in the game, so retake it when the church changes (`tools/take_menu_picture.tscn`). The menu's two scripts must not name anything of the game, or the menu would have to wait for the game before it could be shown.
- **Island:** the west half, with a crag, a pool, heather, beaches and northern cliffs.
- **Harbour town:** the east half. Of its 379 buildings, 365 are still plain blocks (346 of them houses) without rooms. The wall, 17 towers, 3 gates, 10 archways, a quay, 5 jetties and 2 harbour arms are plain too.
- **Church grounds:** a finished, textured church, nuns' house, maids' house, priest's house and orphanage at (252, -129), furnished from the ground floor to the attics. The church tower can be climbed to the belfry, and its clock on the south side really runs (`tower_clock.gd`; set `hours` once the game has its own time).
- **Castle:** the capital's castle on Castle Hill at (432, -109), textured. The outer walls are hollow, with a passage inside, six round towers to climb and a wall walk on top. The buildings are outsides only with shut doors: wall and towers, gatehouse, capital's office, council hall, soldiers' quarters, officers' quarters and a training yard.
- **Guildhall, inn and watch house:** on and near the market, at (250.5, -43), (320, 4.5) and (314, -61). Textured, with rooms, stairs and fireplaces but no furniture yet. The guildhall has a goods hoist from the market floor up to the guilds' hall, the inn a hidden way behind a panel that slides, and the watch house a listening closet between two cells.
- **Furniture:** 824 pieces in the church and its four houses. The Take button uses 816 of them (the rest are lamp chains) and says how: Sit, Lie down, Kneel, Open, Light, Put out, Read, Look, Play, Ring, or a word of its own such as Knead or Pump. Small things can be taken, and keep their look in the bag and in the hand. What is burnt stays gone until the game starts again. Fire lights every lamp, stove and grate, water and frost put them out, and wind blows out bare candles. The detective can draw and cast while sitting down.
- **Daily routines:** 50 people have a day written down for weekdays, Thursdays and Sundays, in `furnishings.json` under `days`. Nobody walks them yet, because there are no other characters and no time of day.
- **Detective's house:** building 279 on the High Street at (397, 5), textured, with rooms on four levels to walk through and no furniture.
- **Doors and windows:** in the detective's house, the church grounds, the guildhall, the inn, the watch house and the castle's walls and gate, 350 parts open and close with the Take button, which then says Open or Close. Most swing. Some slide, lift, drop as a counter or turn on a pin. Their glass is see-through. Doors start shut, except the church's big doors and the castle gate. The castle's five buildings and the plain blocks have no rooms, so theirs stay shut. New models list their openings in a glTF note (see `town/doors_and_windows.gd`).
- **Fire:** burns wood, paper, thread and grass and spreads to what is beside it. Water puts it out. Light wind feeds it, hard wind blows small flames out and drives big ones along. Burnt market goods come back once the detective is 40 m away. Anything lost at sea washes up where it came from.
- **Detective:** from a drawing by Jullien's friend. They wear a tilted top hat with a teal bow and lace ribbon over one eye, ash-green hair in a low knot, a navy coat with teal cord and a patterned hem, a lace jabot with a blue brooch, and tall boots. The coat's length, the boots and the back were guessed, because the drawing stops at the waist. They can walk, run, look around and zoom. The earlier look, with a bowler hat and cape, is kept in the shared folder under `new-game/old-detective/`.
- **Magic:** the player makes every spell. Eight elements and fifteen symbols are dragged onto a page of the book. The elements say what is in the spell, the symbols say what to do with it, and no spell has a name. "How magic works" below has the rules. Everything from before is gone: the fourteen ready spells, their modifiers, and drawing by hand.
- **Shapes of spells:** a spell looks like what it does. Several that stand together are a wall or a pillar built from pieces: laid stones, broken ice, a hedge, a sheet of fire or water, with uneven tops and ends. Bolt shoots an arrow. One spell that stays is a small fire, a bush, a clump of ice or a spring. Thrown spells, circles and floating ones are still balls. Underneath every piece is still one ball, so the rules are the same.
- **Reactions:** any spell that reaches another one mixes into it, whatever their shapes: a thrown ball, an arrow, a zap, a homing ball, a beam, a ring of Area, a circle, or a spell put down in the same place. The one that was there first is the one that changes. Water on a fire gives steam, fire on a wall of ice melts a hole, wind over a wall of water freezes it, and stone raised in a wall of fire becomes melted rock. Each reaction has its own burst, and the top of the screen says what the two became.
- **Crosshair:** in the middle of the screen. It names and outlines what Take would pick up (within 2.5 m), or says what a held page would do there. Holding Cast shows pale outlines of where every ball will go, and letting go casts.
- **The book:** it lies on the market table with a quill and ink, and Draw opens it. The left page has every element and symbol, and the right page is where a spell is made. Drag them across, or tap them. Drag them again to move them, and off the page they go back in the book. The quill inks each by itself, and the words at the top say what the page would do. Done closes the ring, saves the page and puts it on the hotbar. Casting never uses a page up: its ink burns away and seeps back. After the last page there is always an empty one, and all of them are still there the next time the game starts.
- **Words:** players see "element", "symbol" and "page". The code calls a page with a spell on it a page too, and what is in the world a ball.
- **Hidden signs:** eight signs in ink that only shows in the light of a spell, one for each element, on walls round the town and in the detective's house. A rainbow comes down at the nearest that nobody has found. `magic/hidden_mark.gd` says where they are. What they are for is up to the lore.
- **Fire baskets:** 15 iron baskets on posts round the market square and down Harbour Hill, less than ten metres apart. They can be lit, put out and blown out, and come back once nobody is looking.
- **Roofs** are solid. The detective can walk on them, and get up there on a stalk, on a ball of earth that rises, or on a floating rock.
- **Debug menu:** a Debug button at the top left. Its first tab puts a page together with taps, the second has 24 pages that are ready to cast, and the others give any item, sorted by kind. It is for testing and is left out of release builds. New items need adding to the list in `debug/debug_menu.gd`.
- **Items:** a writing table in the market with the book, quill, ink, paper, a pot of slip, a plant, a candle, a lantern, a locket, thread and a broken jug, with a pail, a besom and a chair beside it. 8 hotbar slots and 24 in the bag.
- **Physics:** Jolt moves things. Our own rules add fire, wind, floating and wetting, and our own water engine makes water flow, splash, pool and soak away.
- **Start:** after the menu, in the market, at (290, -12), facing north to the table.

## How magic works

**A spell is a ball of what is in it.** It bursts where it lands, or stays and does the same thing gently. Many balls that touch are a wall with one body. Spells don't hurt living bodies.

| Element | By itself | Some of its mixes |
|---|---|---|
| Fire | Sets fire to what can burn | With water it is steam, with earth melted rock, with dark a fire that gives no light |
| Water | Soaks, fills vessels and puts out fire | With wind it is ice, with earth mud, with dark ink |
| Earth | Lands hard and leaves a heap. It can be stood on | With wind it is dust that shows prints, with nature it takes root and stays |
| Wind | Blows light things about | With nature it sows seeds, with fire and water it rains |
| Nature | Grows what suits the place | With fire it burns and grows back thicker, with light everything opens |
| Light | Lights the place, and shows old footprints and hidden signs | With water it is a lens, with water and wind a rainbow, with earth a stone that goes on glowing |
| Dark | Hides what is in it, and puts lamps out | With light it shows who was here |
| Space | A force field that only the caster can walk through. Balls that go different ways are a door instead | What else is in it is inside: water to swim in, air for the sea bed, a rock that floats and carries, a pocket that swallows things |

Nothing cancels out, and what is missing matters too: fire and water are steam, but with earth they are a hot spring. All 255 mixes do something of their own. Each effect is one line in `Ball.DOES`, and what the later symbols make of it is in `Ball.WITH`. To add an effect, add a line there, never a mix by name.

**The side of the page is the direction,** with ahead at the top. **Inside the ring** a symbol works as the spell leaves the hand, and **outside the ring** once it has landed. The same one twice counts twice.

| Symbol | What it does |
|---|---|
| **Push** | Throws it that way |
| **Zap** | Jumps there along a jagged line |
| **Bolt** | Flies like an arrow, goes into what it hits and works on that alone |
| **Laser** | Sends out a beam. What is solid grows into a bridge |
| **Homing** | Goes for what is aimed at. Otherwise it smells out what its element wants, through doors and up stairs |
| **Stasis** | Stays where it is put |
| **Orbit** | Circles the detective, or what it hit |
| **Spread** | One becomes many, side by side |
| **Raise** | Rises, and lifts whatever is on it. With Spread it makes a wall |
| **Pull** | Draws loose things in. With earth it mends what is broken |
| **Enlarge** | Big enough to walk into |
| **Small** | Fits through a keyhole, and is as strong as before |
| **Area** | A ring runs out over the ground, and everything it passes feels the spell |
| **Strength** | Twice as strong, and no bigger |
| **Linger** | Lasts two and a half times as long, and keeps growing |

- A ball lives for 8 seconds, and for 45 once it is put in its place or somebody leans on it: a bridge, a floating rock, air for the sea bed. Each further kind of element adds a quarter. A ball of all eight never goes out by itself.
- A page takes 12 elements and 14 symbols. One page makes at most 40 balls, and there are at most 40 in the world.
- To keep it light, at most two balls break in one tick, one patch of plants comes up in one tick, and the seeds of one casting come up in at most three places. There is room for 36 square metres of water on the ground at once. More than that soaks away.
- Two spells that meet become one mix. What flies goes into what it meets, what circles goes into what stays, and of two that move alike the later goes into the earlier. What the mix does that neither did alone is the reaction (`Ball.makes_with`), and `magic/look_reaction.gd` shows it. A beam or a ring gives its elements only to a spell that lacks one of them. A throw or a held beam can be aimed at a spell that stands or hangs somewhere.
- A piece of a wall that stops being solid runs out and leaves a hole. A piece that takes something in keeps its size, and anything else grows.
- A spell that goes on has a dial at the top of the screen. Tapping the dial ends it.
- Frost and ice melt by themselves within half a minute, from the edge inwards, and drip. Any flame melts them in a few seconds.

## Not in the game yet

Furniture in the guildhall, the inn, the watch house and the detective's house, rooms in the castle and the ordinary houses, other characters, dialogue, clues, sound, saving where the detective is and what they carry, a Continue button and settings on the menu, day and night, the mainland. What magic does with sounds, letters and other people waits for those. It has not been tested on a real tablet.

Not decided yet by Jullien: what space should be called, and whether magic should ever work on living bodies.

## Still stand-ins

The game's name, every place name, the name "waking ink", and the late Victorian period. The lore decides these. The menu writes the game's name at the top left once the project's name is no longer "New Game".

## Measurements to use

- One unit is one metre. East is +X, south is +Z, up is +Y, and the sea is at 0. The land runs from (-256, -256) to (768, 256).
- The detective is about 1.7 m tall, walks at 2.4 m/s and runs at 6.5 m/s. They can't climb steps or jump, and can wade to 0.9 m deep.
- The camera sits 3.6 m behind them.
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
| Movement | `character/player.gd` |
| Camera, and how it copes with tight rooms | `character/follow_camera.gd` |
| Matching a new shape to a wall or floor | `matter/surface.gd` |
| Picking up, pouring, putting down | `character/hands.gd` |
| Every item's weight, shape and use | `items/items.gd` |
| What is on the market table | `market/market.gd` |
| What the crosshair is on | `character/aim.gd`, `ui/crosshair.gd` |
| What is in a spell, and what each mix does | `magic/ball.gd` |
| What the symbols on a page add up to | `magic/page.gd` |
| Elements and symbols: names, colours, shapes | `magic/page_marks.json`, `magic/page_marks.gd` |
| The book: cover, leaves, dragging, inking | `magic/spell_page.gd`, `marks_leaf.gd`, `book_leaf.gd`, `page_sheet.gd`, `ink_mark.gd`, `page_turn.gd` |
| Its letters, paper and other pictures | `magic/book_print.gd`, `magic/book/` |
| The pages in it, kept in `user://book_of_marks.json` | `magic/book_pages.gd` |
| Holding the book, aiming, the seal, letting go | `magic/page_caster.gd`, `magic/page_aim.gd`, `magic/seal.gd` |
| One casting: where each ball goes and what comes next | `magic/page_cast.gd` |
| One ball in the world | `magic/spell_ball.gd` |
| Walls, beams, Pull and Area | `magic/spell_wall.gd`, `spell_laser.gd`, `spell_pull.gd`, `spell_wave.gd` |
| Homing: what it smells, and the way there | `magic/spell_nose.gd`, `scent.gd`, `way_there.gd` |
| What a ball does where it lands | `magic/touch.gd` |
| Space together: force fields and what is in them | `magic/spell_field.gd`, `in_field.gd`, `field_skin.gd`, `bubble.gd` |
| Space apart: doors | `magic/spell_door.gd`, `door_view.gd`, `door_skin.gd` |
| Light: prints, hidden signs, glowing stones, rainbows | `magic/shine.gd`, `traces.gd`, `hidden_mark.gd`, `light_mark.gd`, `glow_stone.gd`, `rainbow.gd` |
| Dark, and who was here | `magic/darkness.gd`, `memory.gd`, `echo.gd`, `past_steps.gd` |
| What spells leave behind | `magic/growth.gd`, `mound.gd`, `ice.gd`, `frost.gd`, `cloud.gd`, `dust.gd`, `beanstalk.gd`, `updraft.gd`, `matter/mud_prints.gd` |
| How a ball looks | `magic/spell_look.gd`, `magic/spell_beam.gd`, `magic/look/` |
| Walls, pillars and arrows: their pieces and meshes | `magic/look_block.gd`, `magic/look_arrow.gd`, `magic/look_meshes.gd` |
| What is seen when two spells react | `magic/look_reaction.gd` |
| Spells that go on, and their dials | `magic/lasting_spell.gd`, `ui/spell_dial.gd` |
| Making pages for testing | `debug/spell_maker.gd`, `debug/debug_menu.gd` |
| Tests | `tests/` |
| Shared effect shapes: smoke, sparks, dust, trails | `matter/shapes.gd`, `magic/fx.gdshaderinc` |
| Getting every effect ready at the start | `magic/warm_up.gd` |
| Fire on a surface | `matter/blaze.gd` |
| Fire, wind and wetting rules | `matter/matter.gd` |
| Water engine | `matter/water.gd` |
| Hotbar, bag and buttons | `ui/hud.gd` |
| Church grounds model | `town/church-grounds/` |
| Furniture: every piece, its words, who uses it and when | `town/church-grounds/interiors/furnishings.json` |
| How furniture is drawn, lit, used and shared | `town/church-grounds/interiors/furnishings.gd` |
| Guildhall, inn and watch house models | `town/market-buildings/` |
| Detective's house model | `town/detectives-house/` |
| Doors, windows and glass | `town/doors_and_windows.gd`, `town/glass.gdshader` |
| Castle model, which shares the church's textures | `town/castle/` |
| Rules | `CLAUDE.md` |
| Research and sources | `docs/research/` |

## Tests

Run them from the `new-game` folder with Godot 4.8. Each says how many checks failed.

- `godot --headless --path . -s tests/test_mixes.gd`: every mix of elements with every symbol, in a few seconds.
- `godot --headless --path . -s tests/test_looks.gd`: makes and frees the ball of every mix.
- `godot --headless --fixed-fps 60 --path . -s tests/test_scenes.gd`: seventeen scenes in the real town, cast with the real button. `-- 4 13` runs only those two.
- `godot --headless --path . -s tests/test_menu.gd`: starts the game as a player does, through the menu, a touch on Play and the bar.

The first three open `main.tscn` themselves and never see the menu.

Take a thing out of the world with `Matter.current.remove(thing)`, never with `queue_free()`. Godot can crash when something that Jolt still touches is freed.

## Handing something over

Put files in their own folder in the project's shared files, use the measurements above, and message the main game thread with the path and what it is for.

Pictures for a model: set `mipmaps/generate=true` and `detect_3d/compress_to=0` in the `.import` file. Otherwise Godot's editor recompresses them the first time it draws them, which tints the greys.
