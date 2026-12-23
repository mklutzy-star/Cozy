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
- **Furniture:** 824 pieces in the church and its four houses. The Take button uses 816 of them (the rest are lamp chains) and says how: Sit, Lie down, Kneel, Open, Light, Put out, Read, Look, Play, Ring, or a word of its own such as Knead or Pump. Small things can be taken, and keep their look in the bag and in the hand. What is burnt stays gone until the game starts again. Fire lights every lamp, stove and grate, water and frost put them out, and wind blows out bare candles. The detective can draw and cast while sitting down. Nothing stands in a path (rule 15): on 23 December the interiors thread moved 17 pieces, and the nuns' stairs and the priest's study can be walked into again.
- **Daily routines:** 50 people have a day written down for weekdays, Thursdays and Sundays, in `furnishings.json` under `days`. Nobody walks them yet, because there are no other characters and no time of day.
- **Detective's house:** building 279 on the High Street at (397, 5), textured, with rooms on four levels to walk through and no furniture.
- **Doors and windows:** in the detective's house, the church grounds, the guildhall, the inn, the watch house and the castle's walls and gate, 350 parts open and close with the Take button, which then says Open or Close. Most swing. Some slide, lift, drop as a counter or turn on a pin. Their glass is see-through. Doors start shut, except the church's big doors and the castle gate. The castle's five buildings and the plain blocks have no rooms, so theirs stay shut. New models list their openings in a glTF note (see `town/doors_and_windows.gd`).
- **Fire:** burns wood, paper, thread and grass and spreads to what is beside it. Water puts it out. Light wind feeds it, hard wind blows small flames out and drives big ones along. Burnt market goods come back once the detective is 40 m away. Anything lost at sea washes up where it came from.
- **Detective:** from a drawing by Jullien's friend. They wear a tilted top hat with a teal bow and lace ribbon over one eye, ash-green hair in a low knot, a navy coat with teal cord and a patterned hem, a lace jabot with a blue brooch, and tall boots. The coat's length, the boots and the back were guessed, because the drawing stops at the waist. They can walk, run, look around and zoom. The earlier look, with a bowler hat and cape, is kept in the shared folder under `new-game/old-detective/`.
- **Magic:** the player makes every spell as a line of marks in the book, read from left to right: how it goes (Touch, Throw or Self), then any of seven elements (fire, water, air, ice, lightning, nature, earth), then how much (Stronger, Wider, Longer). "How magic works" below has the rules. Two different elements in one line join in the hand and make one of 21 mixes, such as steam, lava or a beanstalk, and what a spell leaves behind reacts with the next one.
- **The magic of before is gone,** as Jullien asked on 23 December ("Not a newnpqge but a rework remove the old magic system"): the eight elements, the fifteen symbols, the ring, the balls, walls, beams and doors, light, dark and space, the hidden signs and the glowing stone. Git keeps all of it. The last commit with it is `deb1366`.
- **Effects:** in the pixel style that Jullien chose. Everything a spell shows is made of squares on one grid of 4 cm, drawn anew twelve times a second, in four flat tones for each element. They come from the magic thread's kit in `flecks/`. The game has added a few recipes of its own there, for what the leftovers do. Each element gathers in the hand, goes its own way, hits, and leaves what it makes: a fire, a puddle, leaves blown off, frost or crystals, a charge in iron, flowers or a bush or a tree, a mound. A shot of several elements shows the squares of each.
- **Crosshair:** in the middle of the screen. It names and outlines what Take would pick up (within 2.5 m). While Cast is held on a thrown line, square dots show its way and a ring shows how wide it lands, and letting go casts. Slide to Cancel to stop.
- **The book:** it lies on the market table with a quill and ink, and Draw opens it. The left page has the thirteen marks, and the right page has the line with its places. The marks are alchemy signs and old runes, which Jullien chose on 23 December ("Use the alchemy signs"). The lore thread drew them in ink as a broad pen draws: black for how it goes, each element in its own colour, red for how much. The two pages show the pen's pictures of them. The hotbar, the page in the hand and the dials draw the same shapes in plain lines. Drag marks across, or tap them. Drag them again to move them, and off the page they go back in the book. The quill draws a bracket over what each "how much" changes. A mark that would change nothing slides back, and the page says why. The name at the top is what the line makes, and the sentence under it reads the line out. Done saves the page and puts it on the hotbar. Casting never uses a page up: its ink burns away and seeps back. After the last page there is always an empty one, and all of them are still there the next time the game starts.
- **Places on a line:** four for now. The plan has up to ten, found as the game goes on, and nothing in the game hands them out yet. The Debug menu has a button that adds one.
- **Words:** players see "mark", "line" and "page". In the code a `SpellLine` is the reading of the marks, a `LineCast` is one casting, and `Acts` are the few things that magic does to the world.
- **Fire baskets:** 15 iron baskets on posts round the market square and down Harbour Hill, less than ten metres apart. They can be lit, put out and blown out, and come back once nobody is looking.
- **Roofs** are solid. The detective can walk on them, and get up there with a leap of air, or on earth that lifts them.
- **Debug menu:** a Debug button at the top left. Its first tab has 30 lines that are ready to cast, and a button for one more place on every line. The other tabs give any item, sorted by kind. It is for testing and is left out of release builds. New items need adding to the list in `debug/debug_menu.gd`.
- **Items:** a writing table in the market with the book, quill, ink, paper, a pot of slip, a plant, a candle, a lantern, a locket, thread and a broken jug, with a pail, a besom and a chair beside it. 8 hotbar slots and 24 in the bag. A bottle of ink holds 20 dips, one for each new spell, and any pool of water at the detective's feet fills it again.
- **Physics:** Jolt moves things. Our own rules add fire, wind, floating and wetting, and our own water engine makes water flow, splash, pool and soak away.
- **Tags:** everything says in words what it is made of, what state it is in and what is special about it (rule 14). Reactions look at those words and never at a thing's name. "Tags" below has all of them.
- **Start:** after the menu, in the market, at (290, -12), facing north to the table.

## How magic works

**A spell is a line of marks: how it goes, then the elements, then how much.** There are thirteen marks, and each always means the same. The plan is the magic thread's, `magic-system/seven/PLAN.md` in the shared folder. What follows is what the game does today.

| How it goes | Does | With Stronger | With Wider | With Longer |
|---|---|---|---|---|
| **Touch** | What is in front of the detective, up to 2.5 m. It begins when Cast is pressed | 5 m | nothing | It goes on while Cast is held |
| **Throw** | Where the crosshair points, up to 25 m, in a low arc. It is aimed while Cast is held and leaves when Cast is let go | Straight and fast, 40 m | Three at once, in a fan | It stays where it lands and goes off five times, 2 seconds apart |
| **Self** | Round the detective | nothing | 3 m round them | nothing |

| Element | Over there | Stronger | Stronger twice | On yourself |
|---|---|---|---|---|
| **Fire** | Lights what burns, warms, dries 3 litres, thaws ice. On bare ground it burns for 20 s | Lights wet things too | Melts stone and soil, which cool to stone again | A ring of flame for 10 s, which lights candles. Stronger it is 1.6 m tall, and stronger twice it rolls out to 4 m |
| **Water** | 5 litres. Wets, fills vessels, puts out fire | 15 litres | 40 litres, a wave that carries things off | Soaked for 20 s. Stronger it puts out every fire within 2 m, and stronger twice within 5 m |
| **Air** | A wind of 5 m/s: leaves, candles. It feeds a fire | 10 m/s: paper, chairs. It blows a small fire out and drives a big one on | 18 m/s | A leap of 2.5 m, then 4.5 m, then 8 m. Keep holding Cast to glide |
| **Ice** | Frost for 20 s. It puts out fire, and water sets hard, also water that runs onto it later | Crystals 1.2 m tall to stand on | Freezes the sea thick enough to walk on | Water freezes round the feet as they walk, for 20 s. Stronger for 60 s, and stronger twice 2 m round them |
| **Lightning** | Strikes the tallest iron within 3 m, or the spot. Lights wicks, and makes a machine turn. Stays in iron for 5 s | Jumps on to three more pieces of iron | Throws things apart and lights wood | A dash of 6 m, then 12 m, then 18 m. A wall stops it |
| **Nature** | What belongs there grows: flowers on the meadow, a plant in its pot once it is watered | A bush | A tree with a solid trunk | Leaves hide them for 20 s while they stand still. Stronger also while they walk slowly, and stronger twice while they run |
| **Earth** | The ground comes up 0.6 m | 1.6 m | 3 m | The ground lifts them as high |

- **Stronger, Wider and Longer change every element before them in the line.** Right after the how they change the how. The same element twice is that element, stronger. Wider is 1 m across without it, then 3 m, 6 m and 10 m. Longer is three times as long, and nine times. That goes for a puddle too, and for what the water has wetted.
- **The elements of a line join before they leave.** Jullien asked for this on 23 December ("Joined them and send to main, tell to implement the mixing"). They gather in the hand one after another, 0.3 seconds apart, and then go as one: one shot, one touch, or one thing round the detective. Thrown wider, three shots go, each with all of it. Longer repeats all of it.
- **Casting is free,** and a page is never used up. Magic never does anything to a living body.
- **What goes on shows as a dial** at the top of the screen. Tapping the dial ends it.
- **Frost and ice thaw by themselves** when their time is up, from the edge inwards, and drip. Any flame melts them in a few seconds.
- **To keep it light:** at most 14 mounds, 24 bushes, 10 trees, 14 patches of plants, 12 clouds, 10 patches of snow, ash or dust, 8 rings of mushrooms and 3 beanstalks stand at once, and of what goes on for a time at most 40 pieces. Past that the oldest goes first. One casting of fire makes at most six fires, and one splash at most sixty drops. There is room for 36 square metres of water on the ground at once. After that the thinnest and farthest puddles make way for new water.
- **Not all of the plan has something to work on yet.** There are no carts for the wind, food doesn't go bad, so frost has nothing to keep, and there is nobody to hide from or to keep out of a ring of flame. Iron that fire has made soft only stays hot for longer. Iron that hard frost has made brittle counts as cracked until it thaws, but no piece of iron can fall into parts yet.

### What two elements make

| Mix | Of | Does |
|---|---|---|
| **Steam** | fire, water | A white cloud for 8 s. Nobody sees who stands in it |
| **Meltwater** | fire, ice | All ice and frost within reach goes to warm water at once. Where there is none, the spell brings 5 litres |
| **Lava** | fire, earth | The ground glows for 10 s, runs on downhill, lights what it meets, and sets as stone |
| **Blast** | fire, lightning | Throws things 9 m/s outwards, opens every door, window, gate, chest and cupboard within 3 m, is meant to break what is cracked, and burns for 4 s |
| **Fire wave** | fire, air | Rolls on for 8 m along the ground and lights what it meets. Wind makes one only of a big fire. It blows a small flame out |
| **Wildfire** | fire, nature | Runs from plant to plant at 2.6 m/s and leaves ash. On bare ground the spell brings the plants |
| **Rain** | water, air | A cloud 3 m up that drifts with the wind for 20 s and rains a litre a second |
| **Beanstalk** | water, nature | A stalk of 7 m to climb for 90 s, or as tall as the wall it grows against. A plant in a pot flowers at once. On the sea three leaves come up that carry a person |
| **Live water** | water, lightning | The puddle and all that touches it is charged for 10 s, and so is iron that stands in it |
| **Ice sheet** | water, ice | A flat sheet to slide on for 20 s. On the sea it carries the detective |
| **Mud** | water, earth | Slow to cross, and keeps footprints |
| **Thunderstorm** | air, lightning | A dark cloud for 20 s that strikes the tallest iron within 3 m every 2 s |
| **Sandstorm** | air, earth | A whirl of sand 2.5 m tall for 12 s. It takes light things round, nobody sees into it, and it settles as dust |
| **Snow** | air, ice | It snows over 3 m. The snow lies for 2 minutes and keeps footprints |
| **Pollen** | air, nature | Gold dust that drifts for 10 s and sticks to things for a minute |
| **Winter sleep** | ice, nature | Plants stop as they are, white all over, until something warm comes |
| **Floating iron** | ice, lightning | Loose iron hangs a metre up for 20 s |
| **Split stone** | ice, earth | A stone that a spell has raised opens in two halves without a sound, and a jug falls into its pieces |
| **Mushrooms** | lightning, nature | Five or six, up to 1.4 m, for good. Whoever comes down on one is thrown up |
| **Magnet stone** | lightning, earth | A stone that pulls loose iron from 4 m for 2 minutes, and whatever has iron on it, such as a pail with its hoops. No brass |
| **Living wall** | nature, earth | A stone with plants all over it that stays for good. On a house wall the plants grow |

- **A mix is as strong, as wide and as long** as the strongest, widest and longest of its two elements.
- **Three or more elements** are worked out from the left, 0.28 seconds apart: the first two make a mix, and the next element meets what that leaves. Fire, earth and water is lava, and then stone in a cloud of steam. The sentence on the page says it in that order.
- **What is there reacts too,** by the same rules, whoever left it and whenever. Lightning on a puddle is live water, water on a raised stone is mud, wind on a fire rolls it on as a wave, fire on flowers is a wildfire. It goes by the tags of what is there:

| Element | What counts as it |
|---|---|
| **Fire** | Whatever burns: a fire on the ground, a lit lamp, candle, stove or fire basket |
| **Water** | Puddles, the pool, the sea, wet ground, and what holds water in a house: tubs, sinks, the pump, the font |
| **Ice** | Frost, ice, and anything frozen |
| **Lightning** | What is still charged |
| **Nature** | What grows: whatever a spell has left, the island's trees, herb beds, plants in the houses |
| **Earth** | Ground that a spell has raised, and stone, soil or clay with a crack, once there is any |
| None of them | Bare ground, grass, paving, walls, floors and roofs. Otherwise every fire on the ground would be lava. Loose things keep the rules that each element has for them, and nothing counts as Air |

- **What a mix leaves can be met again.** The plan has 112 of these reactions, and 31 do their own thing. The 16 that it marks with a star are in the table below. The 15 others are Firm ground, Crystals, Thaw, Ice crust, Hot bang, Runs on, Storm rising, Earthed, Snowfall, Thunderhead, Snow cloud, Thunder, Falls as mud, Up and up, and Tall as a house. The other 81 go by what the leftover counts as until they are built.
- **If a mix finds nothing to work on,** its two elements do their own things there: ice and lightning where there is no iron, or ice and earth where there is no stone.
- **What is simpler than the plan for now:** steam opens no letters and shows no finger marks, because the game has neither. Nothing in the town has a crack, so a blast breaks nothing yet, and nothing can be knocked out of a living wall to grow back. Mushrooms can't be picked, and winter sleep has no food to keep. Pollen sticks only to things, because there is nobody hidden.

| Reaction | What is there | What comes | What happens |
|---|---|---|---|
| **Lava bombs** | lava | lightning | It bursts. 8 to 12 burning lumps fly up to 7 m, and a real hole is left that can be stood in |
| **Brick** | mud | fire | It bakes hard for good, with the footprints that are in it. One print is a loose tile to take along |
| **Wall of glass** | a sandstorm | fire | The sand melts and stands up as a wall 2 m wide. It can be broken |
| **Rainbow** | a rain cloud | fire | It comes down where the nearest hidden thing is |
| **Timber** | a beanstalk | fire | It falls over the way the spell came from, and lies as a bridge for 90 s |
| **Lightning in ice** | live water | ice | A lamp that stays. Fire lets the lightning out again |
| **Rail of ice** | an ice sheet | lightning | Iron hangs over it at one height and glides at a push |
| **Glowing tracks** | snow | lightning | The footprints in it glow, one after the other |
| **Gold shell** | pollen | ice | What the pollen stuck to steps out, and its shape stays in gold |
| **Fairy lights** | winter sleep | lightning | Every bush and plant that sleeps has lights on its twigs until it wakes |
| **Geyser** | steam | earth | It bursts every 4 s for 20 s and throws whoever stands on it up 3 m |
| **Whirlwind** | a storm cloud | air | It lifts what is loose up to 200 kg, pieces of furniture too, and lets go after 4 s |
| **Sails** | floating iron | air | It goes off with the wind at a run |
| **Compass** | a magnet stone | water | The stone floats and turns to the nearest iron that is out of sight. A line shows the way |
| **Steps** | mushrooms | nature | Mushrooms as wide as a step grow up the nearest wall within 6 m, and the detective hops up them |
| **Leaf door** | a living wall | nature | A way through opens, right through the wall of any house, or in an arch if it was a stone. Its leaves draw aside for the detective. Fire takes it, and the wall is whole again |

### Cards and modifiers

- **Each element has a card.** Its look is in `magic/seven/elements.json`: four tones and how it moves. The rest is in `magic/seven/cards.json`: which tags count as it, how it flies, how bright it is, and what it does alone, over there and on yourself, with its numbers for as it is, Stronger and Stronger twice, and the sentences that the book reads out. The file says how to read it.
- **Each "how much" mark is one line there.** It says what it changes: strength, width, time or count (how many side by side). The three that there are change one each. A line can change more than one, and every element obeys it.
- **To change a number,** change it on the card. The page, the aim, the flight and what lands all read it there. If a sentence of the card says that number, change it there too.
- **To add a "how much" mark:** a line under `modifiers` in `cards.json`, and its sign in `marks.json`.
- **To add an element:** a card in `cards.json`, its look and its mixes in `elements.json`, its sign in `marks.json`, and its effects in `flecks/fleck_recipes.gd` (gather, fly and hit). It needs new code only if it does something that no building block does yet.
- **The building blocks** are the few things that magic does to the world. Seven are in `magic/seven/acts.gd`: burn, wet, push, freeze, strike, grow and raise. Nine more are in `more_acts.gd`: cloud, turn, cover, lift, charge, melt, heat, open and break. Seven more, for what leftovers do, are in `left_acts.gd`: throw, put, prints, topple, show, light and point. What an element does on the detective is in `on_self.gd`. `Acts.WORDS` lists the words that each block knows, and a line with any other word goes by what the leftover counts as until the word is added.
- **The mixes and reactions** are lines in `elements.json`, which the magic thread writes. Load that file, never copy it. Which pair makes what is worked out in `reactions/reactions.gd`, which is that thread's too.

## Tags

Every word is in `matter/tags.json`, with what it means and its numbers: how heavy, how long it burns, how tall the flame. A word that isn't there is a mistake, and the test finds it.

- **Made of:** wood, iron, brass, stone, clay, glass, cloth, leather, paper, straw, plant, soil, water, ice, tallow, feather. The first word is what a thing mostly is, and it weighs and burns like that.
- **State,** which only the game changes: wet, burning, hot, frozen, charged.
- **Special:** cracked, opens, machine, food, hidden, living, heap. `living` is for bodies, so that no reaction looks for them. `heap` is for ground that stands up by itself. These two weren't in the list that Jullien saw.

| What | Where its tags are |
|---|---|
| Items | `tags` in `items/items.gd` |
| Furniture | `tags` of each model in `furnishings.json`. They have taken the place of `stuff` |
| Finished buildings | By the paint on each face. `matter/tags.json` says under `paints` what each paint means. **After a building has changed, run `tools/tag_buildings.gd`.** Its first lines say how |
| Plain blocks of the town | `town/town_builder.gd` |
| Trees and boulders | `island/island.gd` |
| Whatever spells leave | Under `tags` in `elements.json`, and in the script of each |

In code, `Matter.current.tags_on(hit)` gives the tags of whatever a ray has hit, and `thing.tags()` those of a loose thing, both with the state it is in now. Never ask for a name.

## Not in the game yet

**Of the new magic:** 81 of the 112 reactions of what the mixes leave have no effect of their own yet and go by what the leftover counts as. They are being built now. The small picture at the foot of the page is still to come too. The broken jug on the market table can't be mended at the moment, because that was a spell of the old magic.

**Of the rest:** furniture in the guildhall, the inn, the watch house and the detective's house, rooms in the castle and the ordinary houses, other characters, dialogue, clues, sound, saving where the detective is and what they carry, a Continue button and settings on the menu, day and night, the mainland. It has not been tested on a real tablet.

Not decided yet by Jullien: what a spell uses up, and whether magic should ever work on living bodies. Until then casting is free and it never does. Also theirs to decide: whether the broken jug and the pot of slip stay on the market table, and whether ink should be filled from plain water, which is a stand-in for the pool of ink that the old magic made.

## Still stand-ins

The game's name, every place name, the name "waking ink", and the late Victorian period. The lore decides these. The menu writes the game's name at the top left once the project's name is no longer "New Game". The names from Genshin Impact that stand under the plain names of the elements come off before a release.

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
| How the detective stands and moves their arms | `character/detective_model.gd` |
| Movement, leaping, gliding and dashing | `character/player.gd` |
| Camera, and how it copes with tight rooms | `character/follow_camera.gd` |
| Matching a new shape to a wall or floor | `matter/surface.gd` |
| Picking up, pouring, putting down | `character/hands.gd` |
| Every item's weight, shape and use | `items/items.gd` |
| What is on the market table | `market/market.gd` |
| What the crosshair is on | `character/aim.gd`, `ui/crosshair.gd` |
| The thirteen marks: names, colours, shapes, and the pen's pictures of them | `magic/seven/marks.json`, `magic/seven/marks/`, `magic/seven/line_marks.gd` |
| Reading a line of marks | `magic/seven/spell_line.gd` |
| The looks of the seven elements, the mixes and the reactions, as data | `magic/seven/elements.json`, `magic/seven/seven.gd` |
| The elements' cards and the "how much" marks, as data | `magic/seven/cards.json`, `magic/seven/cards.gd` |
| Every tag, and what each paint on a building means | `matter/tags.json`, `matter/tags.gd` |
| The tags of the finished buildings, and how to make them again | `town/building_tags.json`, `town/building_tags.gd`, `tools/tag_buildings.gd` |
| The book: cover, leaves, dragging, the line | `magic/spell_page.gd`, `marks_leaf.gd`, `mark_card.gd`, `book_leaf.gd`, `magic/seven/line_sheet.gd`, `page_turn.gd` |
| Its letters, paper and other pictures | `magic/book_print.gd`, `magic/book/` |
| The pages in it, kept in `user://book_of_marks.json` | `magic/book_pages.gd` |
| Holding the book and a page, and the ink that burns off it | `magic/page_caster.gd`, `magic/page_ink.gd` |
| One casting: how the elements gather and leave, the arm, and what meets what where they land | `magic/seven/line_cast.gd` |
| An element on its way, and where a throw will land | `magic/seven/flight.gd`, `magic/seven/aim_mark.gd` |
| What an element does where it lands | `magic/seven/acts.gd` |
| What the mixes do | `magic/seven/more_acts.gd` |
| What the next element does with what a mix left | `magic/seven/left_acts.gd` |
| Everything that such a reaction leaves, and how long it stays | `magic/left.gd`, and one script for each: `crater.gd`, `brick_slab.gd`, `glass_wall.gd`, `rainbow.gd`, `lit_ice.gd`, `gold_shell.gd`, `fairy_lights.gd`, `geyser.gd`, `whirlwind.gd`, `afloat.gd`, `compass.gd`, `mushroom_steps.gd`, `leaf_door.gd` |
| A way through the wall of any building, and mending it | `magic/wall_hole.gd` |
| Where something hidden is | `magic/hidden.gd` |
| Which pair makes what. The magic thread's, taken as it is | `reactions/reactions.gd` |
| What an element does on the detective | `magic/seven/on_self.gd` |
| Lightning that stays in iron | `magic/seven/charge.gd` |
| What spells leave behind | `magic/growth.gd`, `shrub.gd`, `mound.gd`, `crystal.gd`, `ice.gd`, `frost.gd`, `gust.gd`, `beanstalk.gd`, `cloud.gd`, `cover.gd`, `live_water.gd`, `fire_wave.gd`, `mushrooms.gd`, `great_leaves.gd`, `magnet_stone.gd`, `lifted.gd`, `stuck.gd`, `matter/mud_prints.gd` |
| The squares that every effect is made of. The magic thread's, with a few recipes added | `flecks/` |
| Spells that go on, and their dials | `magic/lasting_spell.gd`, `ui/spell_dial.gd` |
| Lines and items for testing | `debug/debug_menu.gd` |
| Tests | `tests/` |
| Smoke and flashes that fire and the world still use | `matter/shapes.gd`, `magic/fx.gdshaderinc` |
| Getting every effect ready at the start | `magic/warm_up.gd` |
| Fire on a surface | `matter/blaze.gd`, `matter/flame.gd` |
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

- `godot --headless --path . -s tests/test_line.gd`: reading lines of marks, without opening the town. 801 checks, in a second.
- `godot --headless --fixed-fps 60 --path . -s tests/test_scenes.gd`: 24 scenes in the real town, cast with the real button. 255 checks. `-- 4 8` runs only those two, so parts of it can run side by side.
- `godot --headless --fixed-fps 60 --path . -s tests/test_tags.gd`: everything has tags, and only words that there are. It reads all items, furniture and buildings, sends a ray to each of the 2559 solid shapes in the town, does so again after 56 spells, and looks for code that asks for a name. 18 checks.
- `godot --headless --fixed-fps 60 --path . -s tests/test_cards.gd`: every element's card is complete, and an element and three "how much" marks that nobody has ever heard of work from their data alone. 27 checks.
- `godot --headless --path . -s res://reactions/check_reactions.gd -- res://magic/seven/elements.json` and then the names of the 23 blocks: the magic thread's check that every mix has what it needs. 1396 checks.
- `godot --headless --path . -s flecks/check_flecks.gd -- magic/seven/elements.json`: plays every effect of the kit once, and checks what the data asks it to show. 73 effects, 5966 checks.
- `godot --headless --path . -s tests/test_menu.gd`: starts the game as a player does, through the menu, a touch on Play and the bar. 20 checks.

The tests in the town share `tests/in_town.gd`, which opens `main.tscn` itself and never sees the menu. Give them an empty folder as `XDG_DATA_HOME`, or they read the pages of whoever played last.

The main game thread makes no films of the game, neither to check its work nor to show it (rule 13). The tests stand in for them.

Take a thing out of the world with `Matter.current.remove(thing)`, never with `queue_free()`. Godot can crash when something that Jolt still touches is freed.

## Handing something over

Put files in their own folder in the project's shared files, use the measurements above, and message the main game thread with the path and what it is for.

Pictures for a model: set `mipmaps/generate=true` and `detect_3d/compress_to=0` in the `.import` file. Otherwise Godot's editor recompresses them the first time it draws them, which tints the greys.
