class_name Ball
extends RefCounted
## What is in one spell, and what comes of it. There is no list of spells. Each element
## gives it one thing, and what it does follows from which of those are there and which
## are missing. No mix is named in here, and no element ever cancels another.
##
## Nothing in the game has to look like a ball. This only keeps track of what is in a
## spell, how big it is and how heavy. It holds no nodes and moves nothing. The page
## makes one, each piece in the world keeps it, and two pieces that touch are put
## together with `join`.

const ELEMENTS: Array[String] = ["fire", "earth", "water", "nature", "wind", "light", "dark", "space"]

## Seconds that a ball lives, and one that is put in its place.
const LIVES := 8.0
const STAYS := 45.0
## How much longer it lives for each other kind of element in it.
const VARIETY := 0.25
## The radius of a ball of one element, in metres.
const RADIUS := 0.22
const LITRES := 10.0

## Everything a ball can do. `needs` and `but` decide it: all of the first have to be
## in the ball and none of the second. `says` is what the page tells the player. The
## game shows the ones with the longest `needs` first, because they are the rarest. Those
## that wait for the game to have sound have `waits`, and the page leaves them out.
const DOES := {
	"burn": {needs = ["fire"], but = ["water"], says = "Sets fire to what can burn."},
	"molten": {needs = ["fire", "earth"], but = ["water"], says = "Melted rock, which cools to stone."},
	"black_fire": {needs = ["fire", "dark"], but = ["water", "light"], says = "Its fire gives no light and no smoke."},
	"flare": {needs = ["fire", "light"], but = ["water", "dark"], says = "Its fire is too bright to look at."},
	"warm": {needs = ["fire", "water"], but = [], says = "Warms, dries and thaws, and burns nothing."},

	"soak": {needs = ["water"], but = ["fire", "wind", "earth"], says = "Soaks what it touches and puts out fire."},
	"chill": {needs = ["water", "wind"], but = ["fire"], says = "Freezes what it touches."},
	"steam": {needs = ["fire", "water"], but = ["earth", "wind"], says = "Bursts into a cloud of steam. Glue lets go in it."},
	"rain": {needs = ["fire", "water", "wind"], but = [], says = "Rains, and the rain is warm."},
	"mud": {needs = ["water", "earth"], but = ["fire", "wind"], says = "Mud, which sticks where it lands and keeps any print."},
	"spring": {needs = ["fire", "water", "earth"], but = ["wind"], says = "Hot water wells up where it lands."},

	"land": {needs = ["earth"], but = [], says = "Lands hard and leaves a heap."},
	"dust": {needs = ["earth", "wind"], but = ["water"], says = "Leaves a fine dust that shows up every print."},

	"grow": {needs = ["nature"], but = [], says = "Makes things grow."},
	"root": {needs = ["nature", "earth"], but = [], says = "Takes root, and stays when the spell is over."},
	"sow": {needs = ["nature", "wind"], but = [], says = "Carries seeds far and wide."},
	"rise_from_ash": {needs = ["nature", "fire"], but = ["water"], says = "Burns away, then grows back thicker."},
	"lush": {needs = ["nature", "water"], but = [], says = "Grows twice as much."},
	"night_flowers": {needs = ["nature", "dark"], but = ["light"], says = "Its flowers glow in the dark."},
	"open_flowers": {needs = ["nature", "light"], but = ["dark"], says = "Everything opens at once."},
	"season": {needs = ["nature", "light", "dark"], but = [], says = "Flowers, fruit and seed, all in a moment."},

	"blow": {needs = ["wind"], but = [], says = "Blows light things about."},
	"hush": {needs = ["wind", "dark"], but = ["light"], waits = true, says = "Carries every sound away."},

	"shine": {needs = ["light"], but = ["dark"], says = "Lights the place and shows what is hidden."},
	"lens": {needs = ["light", "water"], but = ["dark", "fire", "wind", "earth"], says = "Look through it, and things are twice as big."},
	"rainbow": {needs = ["light", "water", "wind"], but = ["dark"], says = "Throws a rainbow that ends where something is hidden."},
	"glow_stone": {needs = ["light", "earth"], but = ["dark"], says = "Leaves stones that go on glowing. Take one along."},

	"hide": {needs = ["dark"], but = ["light"], says = "Hides whatever it covers."},
	"ink": {needs = ["dark", "water"], but = ["light", "fire", "wind"], says = "Runs black, and fills any ink bottle near it."},
	"memory": {needs = ["light", "dark"], but = [], says = "Shows who was here."},

	# Balls of space that touch are one force field. Balls of space from one page that
	# are apart are a door between them instead: `apart` says which of the two it is for.
	"field": {needs = ["space"], but = [], apart = false, says = "A force field. Nothing gets through it but you."},
	"kept_fire": {needs = ["space", "fire"], but = ["water"], apart = false, says = "Nothing can put its fire out."},
	"boiler": {needs = ["space", "fire", "water"], but = ["earth", "wind"], apart = false, says = "Holds its steam in until it bursts like a boiler."},
	"held_water": {needs = ["space", "water"], but = ["fire", "earth", "wind"], apart = false, says = "Holds its water up in the air, to swim in."},
	"floating_rock": {needs = ["space", "earth"], but = [], apart = false, says = "Its rock weighs nothing. It floats, and carries you."},
	"glasshouse": {needs = ["space", "nature"], but = [], apart = false, says = "What grows inside it never wilts."},
	"air": {needs = ["space", "wind"], but = [], apart = false, says = "Keeps its air in, even at the bottom of the sea."},
	"unseen": {needs = ["space", "light"], but = ["dark"], apart = false, says = "Light bends round it, so nobody sees what is inside."},
	"pocket": {needs = ["space", "dark"], but = ["light"], apart = false, says = "Swallows what touches it, and keeps it until you ask."},
	"still": {needs = ["space", "light", "dark"], but = [], apart = false, says = "Time stands still inside it."},

	"door": {needs = ["space"], but = [], apart = true, says = "A door. What goes in one comes out of the other."},
	"both_ends": {needs = ["space", "fire"], but = [], apart = true, says = "Its heat comes out at both ends."},
	"pour": {needs = ["space", "water"], but = [], apart = true, says = "Water runs through it from the higher end."},
	"passage": {needs = ["space", "earth"], but = [], apart = true, says = "Walls don't stop it."},
	"held_open": {needs = ["space", "nature"], but = [], apart = true, says = "Roots hold it open for longer."},
	"ear": {needs = ["space", "wind"], but = [], apart = true, waits = true, says = "You can hear through to the other end."},
	"window": {needs = ["space", "light"], but = [], apart = true, says = "You can see through to the other end."},
	"secret": {needs = ["space", "dark"], but = ["light"], apart = true, says = "Nobody else can see that it is there."},
}

## What laser, bolt, homing, area, strength and orbit make of what is in it. The nine
## older symbols do the same to everything, so they need no list. `needs` and `but` work
## as they do above, and can name an effect as well as an element.
const WITH := {
	# One line of it, from the hand or from where it landed to the first thing it meets.
	# What is solid makes a bar that can be walked on. The rest goes on touching what it hits.
	"laser": {
		"flame_line": {needs = ["burn"], but = [], says = "Lights what it hits and melts ice, from far away."},
		"steam_jet": {needs = ["warm"], but = [], says = "A jet of steam that dries things. Glue lets go in it."},
		"jet": {needs = ["soak"], but = [], says = "A jet that soaks, fills and pushes from far away."},
		"ice_slide": {needs = ["chill"], but = [], says = "Ice grows along it, to walk on."},
		"plaster": {needs = ["mud"], but = [], says = "Mud sets hard along it and makes a bridge."},
		"bridge": {needs = ["earth"], but = ["dust", "mud"], says = "Stone grows along it and makes a bridge."},
		"sandblast": {needs = ["dust"], but = [], says = "Dust blows along it and shows every print."},
		"vine": {needs = ["nature"], but = [], says = "A branch grows along it, to walk along."},
		"gale": {needs = ["wind"], but = [], says = "A gale blows along one line."},
		"sunbeam": {needs = ["shine"], but = [], says = "Bounces off glass, water and metal."},
		"path_of_night": {needs = ["hide"], but = [], says = "Every lamp along it goes out."},
		"tripwire": {needs = ["memory"], but = [], says = "Shows everyone who ever crossed it."},
		"bar": {needs = ["field"], but = [], says = "A bar of force, to walk along or hold things up."},
		"through": {needs = ["door"], but = [], says = "The beam goes in at one door and out of the other."},
	},
	# An arrow. It goes into what it hits and lets go inside, not on the outside.
	"bolt": {
		"burn_inside": {needs = ["burn"], but = [], says = "Burns from the inside, even if the outside is wet."},
		"burst": {needs = ["warm"], but = [], says = "Steam bursts it open from the inside."},
		"soak_through": {needs = ["soak"], but = [], says = "Soaks it right through."},
		"split": {needs = ["chill"], but = [], says = "Freezes in the cracks and splits it."},
		"plug": {needs = ["mud"], but = [], says = "Stops up a leak, and sticks fast."},
		"peg": {needs = ["earth"], but = ["wind", "mud"], says = "Sticks fast in a wall, and bears your weight."},
		"finger_marks": {needs = ["dust"], but = [], says = "Dusts what it hits, and every finger mark shows."},
		"branch": {needs = ["nature"], but = [], says = "Grows a branch where it hits."},
		"pierce": {needs = ["wind"], but = [], says = "Goes right through, and on to the next thing."},
		"mark": {needs = ["shine"], but = [], says = "Marks what it hits. It glows wherever it goes."},
		"pin_shadow": {needs = ["hide"], but = [], says = "Pins its shadow, so it can't move."},
		"last_touch": {needs = ["memory"], but = [], says = "Shows who touched it last."},
		"pin": {needs = ["field"], but = [], says = "Pins it in the air where it was hit."},
		"holes": {needs = ["door"], but = [], says = "Every hole it makes leads to the others."},
	},
	# It goes for what is aimed at. With nothing aimed at, it looks by itself for the
	# nearest thing that any of its elements wants, and takes corners and stairs.
	"homing": {
		"tinder": {needs = ["fire"], but = [], what = "what can burn", says = "Looks for what can burn."},
		"fire": {needs = ["water"], but = [], what = "a fire", says = "Looks for fire."},
		"broken": {needs = ["earth"], but = [], what = "what is broken", says = "Looks for what is broken."},
		"dug_ground": {needs = ["nature"], but = [], what = "bare or dug-up ground", says = "Looks for bare or dug-up ground."},
		"draught": {needs = ["wind"], but = [], what = "the way out", says = "Follows the draught to the way out."},
		"hidden": {needs = ["light"], but = [], what = "what is hidden", says = "Looks for what is hidden."},
		"lamp": {needs = ["dark"], but = [], what = "a light", says = "Looks for lamps and other lights."},
		"danger": {needs = ["space"], but = [], what = "what is coming at you", says = "Gets between you and what comes at you."},
	},
	# A ring that runs out over the ground. Everything it passes feels it as if it had
	# been hit. Walls and shut doors stop it.
	"area": {
		"light_all": {needs = ["burn"], but = ["black_fire"], says = "Every lamp and candle in reach lights at once."},
		"burn_black": {needs = ["black_fire"], but = [], says = "Every lamp in reach burns black."},
		"dry_all": {needs = ["warm"], but = [], says = "Everything in reach is warm and dry."},
		"douse_all": {needs = ["soak"], but = [], says = "Every fire in reach goes out."},
		"freeze_all": {needs = ["chill"], but = [], says = "The ground freezes all round."},
		"soften_all": {needs = ["mud"], but = [], says = "The ground all round goes soft and keeps every print."},
		"quake": {needs = ["earth"], but = ["dust", "mud"], says = "The ground jumps, and everything loose with it."},
		"dust_all": {needs = ["dust"], but = [], says = "Every footprint in reach shows."},
		"meadow": {needs = ["nature"], but = [], says = "A meadow comes up all round."},
		"scatter": {needs = ["wind"], but = [], says = "Everything loose is thrown outwards."},
		"show_all": {needs = ["shine"], but = [], says = "Every hidden mark in reach shows."},
		"lights_out": {needs = ["hide"], but = ["burn"], says = "Every lamp in reach goes out."},
		"gathering": {needs = ["memory"], but = [], says = "Shows everyone who was in the room."},
		"keep_out": {needs = ["field"], but = [], says = "Pushes everything out of the ring and keeps it out."},
		"take_all": {needs = ["door"], but = [], says = "Everything in reach goes through."},
	},
	# As big as before and twice as strong. It also does what it could never do before.
	"strength": {
		"melt_iron": {needs = ["burn"], but = [], says = "Hot enough to light wet wood."},
		"boil_dry": {needs = ["warm"], but = [], says = "Dries a flooded room in a moment."},
		"wave": {needs = ["soak"], but = [], says = "Hits like a wave and carries things off."},
		"hard_ice": {needs = ["chill"], but = [], says = "Its ice stays for twice as long."},
		"brick": {needs = ["mud"], but = [], says = "Sets as hard as brick."},
		"break_stone": {needs = ["earth"], but = ["dust", "mud"], says = "Comes down like a steam hammer."},
		"old_prints": {needs = ["dust"], but = [], says = "Shows even old, faint prints."},
		"tree": {needs = ["nature"], but = [], says = "Shoots up as tall as a tree. Climb it."},
		"lift": {needs = ["wind"], but = [], says = "Lifts a cart, or you."},
		"read_through": {needs = ["shine"], but = [], says = "Shines brighter, and further."},
		"pitch_black": {needs = ["hide"], but = [], says = "No light gets in at all."},
		"long_ago": {needs = ["memory"], but = [], says = "Shows longer ago."},
		"unbroken": {needs = ["field"], but = [], says = "Holds off even what is heavy."},
		"wide_door": {needs = ["door"], but = [], says = "Lets things as big as a cart through."},
	},
	# It circles whoever cast it, and touches what comes near. Once it has landed it
	# circles what it hit.
	"orbit": {
		"lamplighter": {needs = ["burn"], but = ["black_fire"], says = "Lights every lamp you pass."},
		"black_lamps": {needs = ["black_fire"], but = [], says = "Lamps burn black as you pass."},
		"keep_dry": {needs = ["warm"], but = [], says = "Keeps you warm and dry."},
		"fire_guard": {needs = ["soak"], but = [], says = "Puts out any flame that comes near you."},
		"ice_walk": {needs = ["chill"], but = [], says = "Water freezes under your feet as you walk."},
		"no_prints": {needs = ["mud"], but = [], says = "Fills in your footprints behind you."},
		"stones": {needs = ["earth"], but = ["dust", "mud"], says = "Stones that stop what is thrown at you."},
		"print_trail": {needs = ["dust"], but = [], says = "Prints show wherever you walk."},
		"flower_trail": {needs = ["nature"], but = [], says = "Flowers come up wherever you walk."},
		"clear_air": {needs = ["wind"], but = [], says = "Blows everything light away from you."},
		"moon": {needs = ["shine"], but = [], says = "Lights things from every side, so no mark stays hidden."},
		"in_shadow": {needs = ["hide"], but = [], says = "You walk in shadow."},
		"footsteps": {needs = ["memory"], but = [], says = "Shows who came this way before you."},
		"shields": {needs = ["field"], but = [], says = "Shields that turn round you."},
		"ring_of_doors": {needs = ["door"], but = [], says = "What flies in at one side flies out at the other."},
	},
}

## How many of each element.
var parts: Dictionary[String, int] = {}
## True for one of several from the same page that don't touch. Only space minds.
var apart := false


static func of(elements: Array) -> Ball:
	var ball := Ball.new()
	for element: String in elements:
		ball.parts[element] = ball.parts.get(element, 0) + 1
	return ball


func has(element: String) -> bool:
	return parts.get(element, 0) > 0


func much(element: String) -> int:
	return parts.get(element, 0)


## How many elements were put in, counting each one as often as it was.
func count() -> int:
	var all := 0
	for element in parts:
		all += parts[element]
	return all


func kinds() -> int:
	return parts.size()


## All eight at once: it feeds itself, and never goes out.
func is_whole() -> bool:
	return kinds() == ELEMENTS.size()


## Everything it does, with the rarest first.
func does() -> Array[String]:
	var those: Array[String] = []
	for id: String in DOES:
		if can(id):
			those.append(id)
	those.sort_custom(func(a: String, b: String) -> bool:
		var by := _rare(a) - _rare(b)
		return by > 0 or by == 0 and DOES.keys().find(a) < DOES.keys().find(b))
	return those


## True if every element that is in the other is in this one already.
func holds(other: Ball) -> bool:
	return other.parts.keys().all(has)


## What the two of them make together that neither does alone, the rarest first. This is
## what a reaction between two spells is. What waits for the game to have sound isn't one yet.
func makes_with(other: Ball) -> Array[String]:
	return join(other).does().filter(func(id: String) -> bool: return not can(id) and not other.can(id) and not DOES[id].has("waits"))


func can(id: String) -> bool:
	return DOES[id].needs.all(has) and not DOES[id].but.any(has) and DOES[id].get("apart", apart) == apart


## What this symbol makes of it, as the ids in WITH. Empty for the nine that do the same
## to everything.
func with(symbol: String) -> Array[String]:
	var those: Array[String] = []
	for id: String in WITH.get(symbol, {}):
		var one: Dictionary = WITH[symbol][id]
		if one.needs.all(_is) and not one.but.any(_is):
			those.append(id)
	return those


func _is(id: String) -> bool:
	return can(id) if DOES.has(id) else has(id)


static func _rare(id: String) -> int:
	return DOES[id].needs.size() * 10 + DOES[id].but.size()


# --- Its body ------------------------------------------------------------------------

func mass() -> float:
	var frozen := 1.0 if can("chill") else 0.0
	var wet := LITRES * much("water") * (0.1 if can("steam") or can("rain") else 1.0)
	return maxf(15.0 * much("earth") * (0.3 if can("dust") else 1.0) + wet + frozen * 2.0 + 4.0 * much("nature"), 0.3)


## How much of its weight it feels: 1 falls like a stone, 0 hangs in the air, and
## less than 0 rises. A force field weighs nothing, whatever is in it.
func falls() -> float:
	if can("field"):
		return 0.0
	if can("steam") or can("rain"):
		return 0.9 if has("earth") else -0.05
	var pull := (1.0 * much("earth") + 0.9 * much("water") + 0.4 * much("nature")) / count()
	if has("wind"):
		pull *= 0.35
	if pull < 0.12:
		return -0.03 if can("burn") else 0.0
	return pull


## Can be stood on, climbed and leaned against. The detective can walk into and out of
## their own force field from the side, and stand on top of it. A door is open.
func is_solid() -> bool:
	if has("space"):
		return not apart
	return not can("dust") and (has("earth") or has("nature") or can("chill"))


## Nobody walks through this, not even whoever cast it.
func is_rock() -> bool:
	return is_solid() and (has("earth") or not has("space"))


## Its radius for a size: 0 as it is, -1 fits a keyhole, 1 can be walked into.
func radius(size: int) -> float:
	if size < 0:
		return 0.07 if size == -1 else 0.03
	var big: Array[float] = [RADIUS, 1.1, 2.0, 3.0, 4.0]
	return minf(big[mini(size, 4)] * pow(count(), 1.0 / 3.0), 4.0)


## Seconds that it lives, when nothing ends it sooner.
func lives(stays: bool, linger: int) -> float:
	if is_whole():
		return INF
	var roots := 2.0 if can("held_open") else 1.0
	return (STAYS if stays else LIVES) * pow(2.5, linger) * (1.0 + VARIETY * (kinds() - 1)) * roots


# --- How strong each thing is -----------------------------------------------------------

## How strong this is, in the measure its rule in SPELL-BALLS.md uses. A big one has more in
## it. A small one has as much as before. `power` is what Strength makes of it.
func strength(id: String, size := 0, power := 1.0) -> float:
	var more: float = [1.0, 4.0, 8.0, 12.0, 16.0][clampi(size, 0, 4)] * power
	match id:
		"burn", "molten", "warm", "black_fire", "flare": return much("fire") * more
		"soak", "spring", "rain", "mud", "ink": return LITRES * much("water") * more
		"chill": return (0.6 + 0.2 * mini(much("water"), much("wind"))) * more
		"steam": return 1.5 * minf(much("fire"), much("water")) * more
		"land": return 15.0 * much("earth") * more
		"grow":
			var good := 1.0 + (1.0 if can("lush") else 0.0) + (0.5 if has("light") else 0.0) + (0.5 if can("warm") else 0.0)
			return much("nature") * good * (0.5 if can("chill") else 1.0) * more
		"blow": return (5.0 + 3.0 * much("wind")) * sqrt(more)
		# A field shoves like this many kilograms, however little is in it.
		"field": return 40.0 * much("space") * sqrt(more)
		"memory": return (3.0 + mini(much("light"), much("dark"))) * sqrt(more)
		"shine", "hide": return (3.0 + 1.0 * much("light" if id == "shine" else "dark")) * sqrt(more)
	return 1.0


## Two balls that touch become one.
func join(other: Ball) -> Ball:
	var both := Ball.new()
	both.apart = apart
	both.parts = parts.duplicate()
	for element in other.parts:
		both.parts[element] = both.parts.get(element, 0) + other.parts[element]
	return both


## Its own shorthand, in the order of the layers: "earth water nature".
func key() -> String:
	return " ".join(ELEMENTS.filter(has))
