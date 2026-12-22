class_name SpellBook
extends RefCounted
## The seven everyday spells. Each puts its element where the crosshair is, and
## what is there decides the result. Nothing is off limits. `wash` is the colour
## it is painted with in the book of marks, and `says` begins a sentence about it.

const SPELLS := {
	"fire": {element = "Fire", name = "Kindle", says = "Fire", color = Color("ff9a4a"), pale = Color("ffd27a"), wash = Color("e8803f"), gesture = "throw", does = "It puts heat on whatever you aim at."},
	"water": {element = "Water", name = "Fill", says = "Water", color = Color("8fd8f0"), pale = Color("d8f2ff"), wash = Color("5fa9c4"), gesture = "raise", does = "It brings water to wherever you aim."},
	"earth": {element = "Earth", name = "Mend", says = "Earth", color = Color("d99a63"), pale = Color("f0c98a"), wash = Color("b07a42"), gesture = "shut", does = "It holds things together, or raises the ground."},
	"wind": {element = "Wind", name = "Sweep", says = "Wind", color = Color("fbf6e6"), pale = Color("ffffff"), wash = Color("b7b8a0"), gesture = "sweep", does = "It gathers whatever is light enough."},
	"spirit": {element = "Spirit", name = "Keep company", says = "A memory", color = Color("dfeaff"), pale = Color("ffffff"), wash = Color("9da9cf"), gesture = "cup", keeps_paper = true, does = "It shows what a place or a thing remembers."},
	"barrier": {element = "Barrier", name = "Threshold", says = "A wall", color = Color("cfe0ff"), pale = Color("e9f1ff"), wash = Color("7f97cc"), gesture = "halt", seal = "fill", keeps_paper = true, does = "It stands a wall wherever you aim."},
	"nature": {element = "Nature", name = "Quicken", says = "A garden", color = Color("a9d873"), pale = Color("e36a72"), wash = Color("8fb556"), gesture = "raise", keeps_paper = true, does = "It makes things grow wherever you aim."},
}
## What a sign round the mark changes. Any pair not listed here does nothing yet.
const SIGNED := {
	"fire+rest": {name = "Wisp", says = "A wisp", gesture = "cup", seal = "hands", does = "It hatches a small living flame that follows you."},
	"fire+push": {name = "Fire bolt", says = "A bolt of fire", gesture = "throw", seal = "throw", does = "It flies straight and lights whatever can burn."},
	"water+rest": {name = "Freeze", says = "Frost", gesture = "press", does = "It turns water to ice you can walk on, and frosts anything else. Fire melts it."},
	"water+push": {name = "Water bolt", says = "A bolt of water", gesture = "throw", seal = "throw", does = "It flies straight and puts out fires."},
	"spirit+join": {name = "Wake", says = "A waking", gesture = "cup", does = "It wakes a loose thing, which follows you and does what it is for."},
	"barrier+pull": {name = "Bubble", says = "A bubble", gesture = "blow", seal = "land", keeps_paper = false, does = "It blows a bubble round you to walk under water, or round a thing to make it float."},
	"wind+pull": {name = "Whirlwind", says = "A whirlwind", gesture = "sweep", does = "It spins up a whirlwind that goes where you look. Walk into it to ride."},
	"wind+push": {name = "Gust", says = "A gust", gesture = "halt", seal = "throw", does = "It blows hard the way you face. Small flames go out, big ones run."},
	"earth+part": {name = "Open wall", says = "A way through a wall", gesture = "part", does = "It parts a wall like a curtain for half a minute."},
	"earth+rise": {name = "Pillar", says = "A pillar", gesture = "raise", does = "It lifts the ground, and you with it."},
	"nature+rise": {name = "Beanstalk", says = "A beanstalk", gesture = "raise", keeps_paper = false, does = "It grows a beanstalk you can climb. Cast it at your feet to be carried up."},
	"wind+rise": {name = "Updraft", says = "An updraft", gesture = "raise", does = "It carries you and anything light into the air."},
}
## The second basic spell of each element. The first is its mark alone.
const BASIC := {"fire": "rest", "water": "rest", "earth": "part", "wind": "pull", "spirit": "join", "barrier": "pull", "nature": "rise"}
const REACH := 8.0
const BOLT_REACH := 30.0
## Leaves and scraps are too small to aim at. A spell on the ground takes them in.
const TOO_SMALL := ["leaf", "strip", "pulp"]
## A free-standing Threshold wall, across and up.
const WALL := Vector2(2.2, 1.7)
## How far apart the pieces of a jug can lie.
const PIECES_WITHIN := 2.5
const IN_THE_WAY := {why = "Something stands there", hint = "Find a clear bit of floor for it."}
## Half the angle in front of the detective, in radians.
const ASIDE := 0.9


## What the spell would do where the crosshair is: {things, at, label}, and
## `normal` and `stuff` for a surface, `wide` for the ring that marks it, or
## `gap` for a wall.
static func target(spell: String, sign_name: String, aim: Aim, market: Market) -> Dictionary:
	if sign_name:
		return _signed_target(spell + "+" + sign_name, aim)
	if spell == "wind":
		var wide := 6.0 if Inventory.current.find("besom") else 3.0
		return _on_ground(aim.spot(REACH), wide, "Sweep to here")
	if spell == "barrier":
		var gap := market.aimed_gap(aim, REACH)
		if gap:
			return {things = [] as Array[Thing], at = gap.at, gap = gap, pane = gap, label = "Shut this gap"}
		var at := aim.spot(REACH, 1.0)
		var way := at - aim.feet
		gap = {at = at, turn = Basis(Vector3.UP, atan2(-way.x, -way.z)), wide = WALL.x, tall = WALL.y}
		return {things = [] as Array[Thing], at = at, gap = gap, pane = gap, free = true, label = "Put a wall here"}
	var thing := aim.pick(REACH, func(t: Thing) -> bool: return not t.id in TOO_SMALL and not (spell == "earth" and t.spell_on))
	var lamp := _on_lamp(spell, aim, REACH, thing)
	if lamp:
		return lamp
	if thing:
		return _on_thing(spell, thing)
	match spell:
		"earth":
			return _on_ground(aim.spot(REACH, Mound.WIDE + 0.45), Mound.WIDE, "Raise the ground")
		"spirit":
			return _on_ground(aim.spot(REACH), 0.5, "See who was here")
	return _on_surface(spell, aim)


## Every sign that works on an element, with its two basic spells first.
static func signs_for(element: String) -> Array[String]:
	var signs: Array[String] = ["", BASIC[element]]
	for both: String in SIGNED:
		if both.get_slice("+", 0) == element and both.get_slice("+", 1) != BASIC[element]:
			signs.append(both.get_slice("+", 1))
	return signs


## Every element that a sign works on.
static func elements_for(sign_name: String) -> Array[String]:
	var those: Array[String] = []
	for element: String in SPELLS:
		if SIGNED.has(element + "+" + sign_name):
			those.append(element)
	return those


## A spell's name, colours and what it does, with its sign.
static func words(spell: String, sign_name := "") -> Dictionary:
	var all: Dictionary = SPELLS[spell].duplicate()
	all.merge(SIGNED.get(spell + "+" + sign_name, {}), true)
	return all


static func _signed_target(both: String, aim: Aim) -> Dictionary:
	match both:
		"fire+rest":
			return {things = [] as Array[Thing], at = aim.feet + Vector3(aim.way.x, 0, aim.way.z).normalized(), label = "Hatch a wisp"}
		"water+rest":
			return _to_freeze(aim)
		"fire+push", "water+push":
			var thing := aim.pick(BOLT_REACH, func(t: Thing) -> bool: return not t.id in TOO_SMALL)
			var lamp := _on_lamp(both.get_slice("+", 0), aim, BOLT_REACH, thing)
			if lamp:
				return lamp
			if thing:
				var found := _on_thing(both.get_slice("+", 0), thing)
				found.at = thing.middle()
				return found
			var stuff := Matter.current.stuff_of(aim.hit.collider, aim.point) if aim.hit else ""
			if aim.hit and aim.hit.collider is Furnishings:
				stuff = _piece_name(aim)
			return {things = [] as Array[Thing], at = aim.point, label = "Throw it at the %s" % {"soil": "ground"}.get(stuff, stuff) if stuff else "Throw it"}
		"wind+push":
			return {things = [] as Array[Thing], at = aim.feet + Vector3(aim.way.x, 0, aim.way.z).normalized() * REACH, from = aim.feet, label = "Blow this way"}
		"spirit+join":
			var sleeper := aim.pick(REACH, func(t: Thing) -> bool: return not t.id in TOO_SMALL and not t.spell_on and not Awake.in_thing(t))
			if sleeper == null:
				return {why = "Aim at a loose thing", hint = "A chair, a pail, a broom: anything you could carry or shove."}
			return {things = [sleeper] as Array[Thing], at = sleeper.global_position, label = "Wake the %s" % sleeper.facts.name.to_lower()}
		"barrier+pull":
			var loose := aim.pick(REACH, func(t: Thing) -> bool: return not t.id in TOO_SMALL and not t.spell_on and t.afloat == null and not Awake.in_thing(t))
			if loose:
				return {things = [loose] as Array[Thing], at = loose.global_position, label = "Float the %s in a bubble" % loose.facts.name.to_lower()}
			return {things = [] as Array[Thing], at = aim.feet + Vector3(aim.way.x, 0, aim.way.z).normalized(), seal = "hands", label = "Blow a bubble round you"}
		"wind+pull":
			var found := _on_ground(aim.spot(REACH, 1.8), 0.9, "Start a whirlwind")
			found.merge(_open_water(aim), true)
			return found
		"earth+part":
			return _on_wall(aim)
		"earth+rise":
			return _on_ground(_near_feet(aim), 1.2, "Raise a pillar") if _has_room(_near_feet(aim)) else IN_THE_WAY
		"nature+rise":
			var spot := _near_feet(aim)
			if Beanstalk.under(spot):
				return {things = [] as Array[Thing], at = spot, stuff = "vine", normal = Vector3.UP, wide = 0.9, label = "Make it grow taller"}
			if Beanstalk.plan(spot).is_empty():
				return {why = "There's no room for it here", hint = "A beanstalk needs open sky, or a high ceiling."}
			if not _has_room(spot):
				return IN_THE_WAY
			return _on_ground(spot, 0.9, "Grow a beanstalk")
		"wind+rise":
			return _on_ground(_near_feet(aim), Updraft.WIDE, "Start an updraft")
	return {why = "", hint = ""}


## Looking down at your own feet puts it right under you.
static func _near_feet(aim: Aim) -> Vector3:
	var flat := Vector2(aim.point.x - aim.feet.x, aim.point.z - aim.feet.z)
	return aim.feet if flat.length() < 1.3 else aim.spot(REACH, 1.3)


static func _on_wall(aim: Aim) -> Dictionary:
	var no := {why = "Aim at a wall", hint = "Stand within 8 metres of a wall and point the crosshair at it."}
	if aim.hit.is_empty() or aim.away(aim.hit.position) > REACH or absf(aim.hit.normal.y) > 0.4:
		return no
	var body: Node = aim.hit.collider
	if body is Thing or body is Furnishings or body.has_meta("stuff") or body.name == "GroundBody" or body is Mound:
		return no
	var out := Vector3(aim.hit.normal.x, 0, aim.hit.normal.z).normalized()
	var foot: Vector3 = aim.hit.position + out * 0.3
	var under := Matter.current.ray(foot, foot + Vector3.DOWN * REACH, Matter.GROUND)
	foot.y = under.position.y if under else aim.feet.y
	# Not on top of a ledge: the ground you would walk in from.
	var before := Matter.current.ray(foot + out * 0.65 + Vector3.UP * 0.3, foot + out * 0.65 + Vector3.DOWN * 2.0, Matter.GROUND)
	if before and before.position.y < foot.y - 0.2:
		foot.y = before.position.y
	foot -= out * 0.3
	# There has to be wall on both sides of the way through.
	for side: float in [-0.75, 0.75]:
		for high: float in [0.9, 2.2]:
			var from := foot + out.cross(Vector3.UP) * side + Vector3.UP * high
			if Matter.current.ray(from + out * 0.4, from - out * 0.4, Matter.GROUND).is_empty():
				return {why = "Not enough wall here", hint = "It needs a flat stretch of wall, a little wider than a door."}
	var turn := Basis(out.cross(Vector3.UP), Vector3.UP, -out)
	return {things = [] as Array[Thing], at = foot, door = Transform3D(turn, foot), label = "Open this wall",
		pane = {at = foot + out * 0.08, turn = turn, wide = 1.3, tall = Opening.TALL}}


static func _on_ground(at: Vector3, wide: float, label: String) -> Dictionary:
	return {things = [] as Array[Thing], at = at, normal = Vector3.UP, wide = wide, label = label}


static func _on_surface(spell: String, aim: Aim) -> Dictionary:
	var found := _on_ground(aim.spot(REACH), 0.35, "")
	if aim.hit and aim.away(aim.hit.position) < REACH:
		found.at = aim.hit.position
		found.normal = aim.hit.normal
		found.stuff = Matter.current.stuff_of(aim.hit.collider, found.at)
	else:
		found.stuff = Matter.current.stuff_of(Matter.current.ground_body(), found.at)
	found.merge(_open_water(aim), true)
	match spell:
		"fire":
			found.label = {"wood": "Set the wood alight", "vine": "Set the beanstalk alight", "soil": "Burn the grass", "water": "Boil the water", "ice": "Melt the ice"}.get(found.stuff, "Scorch the stone")
			if aim.hit and aim.hit.collider is Furnishings and found.at == aim.hit.position:
				found.label = ("Set the %s alight" if found.stuff == "wood" else "Scorch the %s") % _piece_name(aim)
		"water":
			found.label = "Pour water here"
		"nature":
			found.wide = 0.5
			found.label = "Grow something here" if found.stuff != "vine" else "Make it grow taller"
	return found


## A lamp, candle or stove in a room, for fire, water or frost. Empty if there is
## none, or if a loose thing is nearer the crosshair.
static func _on_lamp(spell: String, aim: Aim, reach: float, thing: Thing) -> Dictionary:
	var lamp := Furnishings.lamp_at(aim, reach) if spell in ["fire", "water", "frost"] else {}
	if lamp.is_empty() or thing and (thing.middle() - aim.eye).angle_to(aim.way) < lamp.off:
		return {}
	var piece: Furnishings.Piece = lamp.piece
	if spell != "fire" and not piece.lit:
		return {}
	var label := "Put out the %s"
	if spell == "fire":
		label = "The %s is already lit" if piece.lit else "Light the %s"
	return {things = [] as Array[Thing], at = lamp.at, normal = Vector3.UP, wide = 0.2, stuff = "lamp", lit = piece.lit, label = label % piece.title.to_lower()}


## What the furniture under the crosshair is called.
static func _piece_name(aim: Aim) -> String:
	var piece: Furnishings.Piece = aim.hit.collider.piece_at(aim.hit.position)
	return piece.title.to_lower() if piece else "furniture"


## True if no furniture stands right where something is going to come up.
static func _has_room(at: Vector3) -> bool:
	var head := at + Vector3.UP * 1.6
	var under := Matter.current.ray(head, at + Vector3.UP * 0.05, Matter.BIG)
	return under.is_empty() or not under.collider is Furnishings


## Where the crosshair meets the sea or the tarn, if it does: {at, open_water}.
static func _open_water(aim: Aim) -> Dictionary:
	var level := Matter.current.water_top(aim.point)
	if level < aim.point.y or aim.eye.y < level or aim.way.y > -0.001:
		return {}
	var at := aim.eye + aim.way * ((level - aim.eye.y) / aim.way.y)
	var flat := Vector2(at.x - aim.feet.x, at.z - aim.feet.z).limit_length(REACH)
	at = Vector3(aim.feet.x + flat.x, level, aim.feet.z + flat.y)
	if Matter.current.water_top(at) != level:
		return {}
	return {at = at, open_water = true, normal = Vector3.UP, stuff = "water"}


static func _to_freeze(aim: Aim) -> Dictionary:
	var thing := aim.pick(REACH, func(t: Thing) -> bool: return not t.id in TOO_SMALL)
	var lamp := _on_lamp("frost", aim, REACH, thing)
	if thing and lamp.is_empty():
		var label := "Frost the %s"
		if thing.lit or thing.burning >= 0.0:
			label = "Freeze out the fire on the %s"
		elif thing.litres > 0.05:
			label = "Freeze the water in the %s"
		elif thing.damp > 0.0:
			label = "Freeze the %s where it is"
		return {things = [thing] as Array[Thing], at = thing.global_position, label = label % thing.facts.name.to_lower()}
	if lamp:
		return lamp
	var found := _on_surface("water", aim)
	found.wide = 1.2
	found.label = {"water": "Freeze the puddle", "ice": "Freeze it harder"}.get(found.stuff, "Frost the %s" % {"soil": "ground"}.get(found.stuff, found.stuff))
	if aim.hit and aim.hit.collider is Furnishings and found.at == aim.hit.position:
		found.label = "Frost the %s" % _piece_name(aim)
	if found.has("open_water"):
		found.label = "Freeze the tarn" if found.at.y > 1.0 else "Freeze the sea"
	return found


static func _on_thing(spell: String, thing: Thing) -> Dictionary:
	var title: String = thing.facts.name.to_lower()
	var things: Array[Thing] = [thing]
	var label := ""
	match spell:
		"fire":
			if thing.afloat:
				label = "Burst the bubble round the %s"
			elif thing.frozen > 0.0:
				label = "Thaw the ice in the %s"
			elif thing.facts.has("wick"):
				label = "Light the %s" if not thing.lit else "The %s is already lit"
			elif thing.litres > 0.05:
				label = "Warm the water in the %s"
			elif thing.cold > 3.0 and thing.burning < 0.0:
				label = "Melt the frost off the %s"
			elif thing.damp > 0.0:
				label = "Dry the %s"
			elif Matter.BURNS_FOR.has(thing.facts.stuff):
				label = "Burn the %s"
			elif thing.facts.stuff in Matter.METALS:
				label = "Heat the %s red-hot"
			else:
				label = "Bake the %s"
		"water":
			if thing.frozen > 0.0:
				label = "Pour water over the %s"
			elif thing.lit or thing.burning >= 0.0:
				label = "Put out the %s" if not thing.facts.has("sheltered") else "Soak the %s"
			elif thing.facts.has("litres") and thing.litres < thing.facts.litres - 0.05:
				label = "Fill the %s"
			elif thing.facts.has("soil"):
				label = "Water the %s"
			else:
				label = "Soak the %s"
		"earth":
			var pieces := _pieces_near(thing)
			if pieces.size() >= 3:
				return {things = pieces, at = thing.global_position, label = "Join %d jug pieces" % pieces.size()}
			label = "Seal the crack in the %s" if thing.leaking else "Hold the %s in place"
		"spirit":
			label = "See who sat in the %s" if thing.facts.has("seat") and thing.global_basis.y.y > 0.8 else "See where the %s has been"
		"nature":
			label = "Wake the %s" if thing.facts.has("soil") and not thing.bloomed else "Make the %s sprout"
	return {things = things, at = thing.global_position, label = label % title}


static func _pieces_near(piece: Thing) -> Array[Thing]:
	var pieces: Array[Thing] = []
	if not piece.facts.has("shard"):
		return pieces
	var middle := piece.global_position
	for thing in Matter.current.things:
		if thing.facts.has("shard") and thing.is_inside_tree() and thing.global_position.distance_to(middle) < PIECES_WITHIN:
			pieces.append(thing)
	pieces.sort_custom(func(a: Thing, b: Thing) -> bool: return a.global_position.distance_to(middle) < b.global_position.distance_to(middle))
	return pieces


## The best thing in front: near, and close to straight ahead.
static func nearest(feet: Vector3, ahead: Vector3, reach: float, fits: Callable) -> Thing:
	var best: Thing = null
	var least := INF
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or not fits.call(thing):
			continue
		var way := thing.global_position - feet
		if absf(way.y) > 2.0:
			continue
		way.y = 0.0
		var aside := way.angle_to(ahead) if way.length() > 0.35 else 0.0
		var score := way.length() + aside * 1.5
		if way.length() < reach and aside < ASIDE and score < least:
			least = score
			best = thing
	return best
