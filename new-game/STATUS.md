# Where the game stands

Read this first if you are working on the game from another chat. Only the main game thread, "Build island and main character", changes the game. Everyone else can read all of it and hand over plans, writing or data.

_Last updated 23 December 2026._

## In the game now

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
- **Magic:** two basic spells for each of the seven elements, drawn in a book with a quill. The first is the element's mark alone, and the second is the mark with one symbol. The table below says what they do. Five more spells with a symbol go with them: Fire bolt, Water bolt, Pillar, Gust and Updraft. They work on anything, and what happens depends on what it is made of. A drawn spell is kept as an item until it is cast. Each burns its paper differently, and some keep their paper while they last.
- **Crosshair:** in the middle of the screen. It names and outlines what Take would pick up (within 2.5 m) or what a held spell would act on (within 8 m). Holding Cast aims, letting go casts.
- **Drawing book:** drawing takes the book of marks, a quill, ink and paper, all on the market table. The screen is the book lying open. The right page is the sheet to draw on. The left page lists an element's spells, picked with the seven tabs on its edge, and tapping one puts it on the sheet to trace. A red ribbon on the top left corner turns the left page to the six symbols, which show what each would make of the chosen element. A symbol can be tapped, or dragged anywhere on the page, inside the ring or in the corners outside it, where it stays in red to trace. A round grip beside it moves it, and off the page it goes back in the book. Symbols can also be drawn freely, without a red one. They stand upright wherever they are. Fourteen fit on a page, in any mix. The six symbols choose the spell. After them come three pages of modifiers, which change how any spell is cast. The book reads the ring back as a sentence, such as "A bolt of fire that lasts twice as long." Where a symbol sits doesn't change the spell yet. Lines can come in any order and with pauses: the ink stays while a mark or a symbol is half drawn, and the page turns to an element only when it is sure. Tapping a tab says which element is meant. Undo takes back one line at a time, and ink that does nothing turns pale. The ring can be any size.
- **Words:** players see "mark" for an element's drawing and "symbol" for everything drawn round it. The code calls the six that choose a spell signs, and the rest modifiers.
- **Fire baskets:** 15 iron baskets on posts round the market square and down Harbour Hill, less than ten metres apart. They can be lit, put out, blown out, woken or floated away, and come back once nobody is looking.
- **Roofs** are solid now. The detective can walk on them, and get up there with a beanstalk or a whirlwind.
- **Debug menu:** a Debug button at the top left gives any item or ready-drawn spell, sorted by kind. The fourteen basic spells are on its first tab. It is for testing and is left out of release builds. New items need adding to the list in `debug/debug_menu.gd`.
- **Items:** a writing table in the market with the book, quill, ink, paper, one helper item for each spell, a broken jug and a candle. 8 hotbar slots and 24 in the bag.
- **Physics:** Jolt moves things. Our own rules add fire, wind, floating and wetting, and our own water engine makes water flow, splash, pool and soak away.
- **Start:** in the market, at (290, -12), facing north to the table.

## The fourteen basic spells

| Element | Mark alone | Mark and one symbol |
|---|---|---|
| Fire | **Kindle** lights or heats whatever it is aimed at | **Wisp** hatches a small living flame that follows, lights what you look at, and can be sent |
| Water | **Fill** fills a vessel, or drenches a spot | **Freeze** makes ice to walk on that grows ahead of you, and frost on anything else |
| Earth | **Mend** joins broken pieces, holds a thing fast, or raises the ground | **Open wall** parts any wall for half a minute |
| Wind | **Sweep** gathers up everything light | **Whirlwind** goes where you look, picks things up, takes up fire, water or frost, and can be ridden, even over water |
| Spirit | **Keep company** shows who was here, or who passed and where they walked | **Wake** brings a loose thing to life. It follows and does what it is for: a pail fetches water to fires, a besom sweeps, a quill draws |
| Barrier | **Threshold** stands a wall that nothing passes, and bolts bounce off | **Bubble** lets the detective walk under water and fall softly, or makes a thing float |
| Nature | **Quicken** grows what suits the place: meadows, fireweed on burnt ground, toadflax on walls, lilies on water, snowdrops through frost, blossom on old wood | **Beanstalk** can be climbed, or carries up whoever stands on it. Water makes it taller, and fire runs up it |

The spells act on each other: water puts out fire, wind drives it, frost holds water, and flowers grow when watered and burn when lit. Frost and ice melt by themselves within half a minute, from the edge inwards, and drip. Any flame melts them in a few seconds, on things, on the ground, in puddles and on the sea.

## Modifiers

They work on all nineteen spells, and any number can be piled up. The same one twice counts twice. The plan for all 28 is in the shared folder, `magic-system/MODIFIERS.md`. In the game so far:

| Symbol | What it does |
|---|---|
| **Linger** | Lasts twice as long for each one. The ring stays on the ground and burns down like a fuse |
| **Flash** | Over in a blink, at twice the strength |
| **Keep** | Lasts for as long as its paper hangs there. Nothing else can change what it holds. Twelve at once |
| **Knot** | One paper, three casts, each stronger than the last |
| **Parcel** | Wraps the spell up to carry and throw. It opens where it lands, or when it burns |
| **Leap** | Goes on to the nearest thing of the same name within 10 m, and so on, up to 24 times. On open ground it hops ahead |

The others can be read off the page but say that the ink doesn't know them yet. `Symbols.READY` lists the ones that work.

## Not in the game yet

From the free-magic design: three spell sizes, mixing marks, rings inside rings, symbols on elements they don't change yet, dangers, and people who chase. Also furniture in the guildhall, the inn, the watch house and the detective's house, rooms in the castle and the ordinary houses, other characters, dialogue, clues, sound, saving, day and night, the mainland. It has not been tested on a real tablet.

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
| Detective's look | `character/source/`, `character/detective_builder.gd`, `character/character.gdshader` |
| Movement | `character/player.gd` |
| Camera, and how it copes with tight rooms | `character/follow_camera.gd` |
| Matching a new shape to a wall or floor | `matter/surface.gd` |
| Picking up, pouring, putting down | `character/hands.gd` |
| Every item's weight, shape and use | `items/items.gd` |
| What is on the market table | `market/market.gd` |
| What the crosshair is on | `character/aim.gd`, `ui/crosshair.gd` |
| Spells: names, what each can be aimed at, which are basic | `magic/spell_book.gd` |
| What each element's spells do | `magic/spells/` |
| Every symbol's shape, name and words | `magic/modifiers.json`, `magic/symbols.gd` |
| What the modifiers on a ring add up to | `magic/manner.gd` |
| One casting of a spell, and the clock it runs on | `magic/casting.gd`, `magic/lasting_spell.gd` |
| Where most modifiers do their part | `landed` in `magic/spell_effects.gd`, `magic/leap.gd`, `parcel.gd`, `wind_knots.gd`, `blink.gd`, `anchor.gd` |
| Casting: drawing, aiming, the seal, letting go | `magic/spell_caster.gd`, `magic/seal.gd` |
| The drawing book: its cover, tabs, ribbon and what it says | `magic/spell_page.gd`, `magic/mark_card.gd`, `magic/bookmark.gd` |
| Its left page: spells, symbols, and how it turns | `magic/spells_leaf.gd`, `magic/symbols_leaf.gd`, `magic/page_turn.gd` |
| Its letters, paper and other pictures | `magic/book_print.gd`, `magic/book/` |
| The sheet, the red symbols to trace, and reading what is drawn | `magic/spell_paper.gd`, `magic/symbol_guides.gd`, `magic/mark_reader.gd`, `magic/symbol_reader.gd`, `magic/point_cloud.gd` |
| Things a spell leaves in the world | `magic/wisp.gd`, `ice.gd`, `opening.gd`, `mound.gd`, `whirlwind.gd`, `awake.gd`, `threshold.gd`, `bubble.gd`, `growth.gd`, `butterfly.gd`, `beanstalk.gd`, `bolt.gd`, `updraft.gd` |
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

## Handing something over

Put files in their own folder in the project's shared files, use the measurements above, and message the main game thread with the path and what it is for.

Pictures for a model: set `mipmaps/generate=true` and `detect_3d/compress_to=0` in the `.import` file. Otherwise Godot's editor recompresses them the first time it draws them, which tints the greys.
