class_name Matter
extends Node3D
## The game's physics rules. Jolt handles weight, falling, collisions and
## friction. This adds what Jolt has no idea of: fire, wind, floating and what
## water does to things. Water itself flows in water.gd.
##
## Fire, water and wind change things, and change each other. Things don't
## change each other. Distances are metres, weights kilograms, water litres.

const GROUND := 1
const SMALL := 2
const BIG := 4
const BARRIER := 8
const PLAYER := 16
## Round the detective's bubble. It only stops drops, bolts and wind.
const SHELL := 32

const AIR_DENSITY := 1.21
## A flat plate facing the wind.
const DRAG := 1.12
const WATER_DENSITY := 1000.0
const SPILL_RATE := 4.0
const LEAK_RATE := 0.1
const SOIL_STAYS_WET := 300.0
const FLAME_REACH := 0.13
## A burning chair or a blaze on the ground heats things from further off.
const BLAZE_REACH := 0.45
## Seconds that a fire spell goes on warming the spot it struck, and how far round.
const STRIKE_WARMS := 1.2
const STRIKE_REACH := 1.5
## Seconds each stuff burns for. Anything not listed doesn't burn.
const BURNS_FOR := {"paper": 3.0, "leaf": 3.0, "thread": 3.0, "feather": 3.0, "straw": 5.0, "wool": 9.0, "leather": 12.0, "wood": 25.0}
## Seconds beside a flame before each catches. Wood needs a big flame.
const CATCH_AFTER := {"paper": 1.0, "leaf": 1.0, "thread": 1.0, "feather": 1.0, "straw": 1.0, "wool": 3.0, "leather": 4.0, "wood": 6.0}
const METALS := ["iron", "brass"]
const STAYS_DAMP := 90.0
const STAYS_HOT := 20.0
const STAYS_STUCK := 60.0
const STAYS_FROZEN := 30.0
## How many times as fast ice goes in the heart of a fire.
const FIRE_THAWS := 14.0
## Kilograms per cubic metre, for floating.
const DENSITY := {
	"feather": 300.0, "paper": 800.0, "leaf": 500.0, "thread": 900.0, "wood": 600.0, "leather": 850.0, "tallow": 900.0,
	"straw": 250.0, "wool": 400.0, "glass": 2500.0, "clay": 1900.0, "iron": 3000.0, "brass": 8500.0,
}
const SHINY: Array[String] = ["water", "ice", "glass", "iron", "brass"]
## Everything that has walls and floors, beside this in the game.
const BUILDINGS: Array[String] = ["Town", "ChurchGrounds", "Castle", "DetectivesHouse", "Guildhall", "Inn", "WatchHouse"]

## Something hot has touched this spot.
signal heated(at: Vector3)
## Water or frost has put out what burns round here.
signal doused(at: Vector3, reach: float)
## This has burnt up, and is about to be gone.
signal burnt_up(thing: Thing)
## A wind is blowing here, in metres a second.
signal blown(centre: Vector3, reach: float, wind: Vector3)

static var current: Matter

var things: Array[Thing] = []
## True while the detective draws: everything waits.
var paused := false: set = _set_paused

var blazes: Array[Blaze] = []
var water := Water.new()
## Everything that gives off heat: where it is, and how far off it is felt.
var warm_spots: Array[Vector4] = []
## Where something hot has just been: [spot, how far round, seconds that it goes on].
var _struck: Array[Array] = []
var _since_fire := 0.0
## The few lamps that flames and spells share, and how long ago they were shared out.
var _lamps := Glow.lamps()
var _since_shared := 1.0
@onready var _island: Island = get_node_or_null("../Island")


func _enter_tree() -> void:
	current = self


func _ready() -> void:
	add_child(water)
	for lamp in _lamps:
		add_child(lamp)
	heated.connect(func(at: Vector3) -> void: warm(at, STRIKE_REACH, STRIKE_WARMS))


func _exit_tree() -> void:
	paused = false
	for thing in things:
		if is_instance_valid(thing) and not thing.is_inside_tree():
			thing.queue_free()


func _process(delta: float) -> void:
	Glow.follow(_lamps, delta)
	_since_shared += delta
	var eye := get_viewport().get_camera_3d()
	if _since_shared > 0.15 and eye:
		_since_shared = 0.0
		Glow.share_out(_lamps, eye.global_position)


func add(thing: Thing) -> void:
	if not things.has(thing):
		things.append(thing)


func remove(thing: Thing) -> void:
	things.erase(thing)
	thing.return_look()
	thing.queue_free()


func _set_paused(value: bool) -> void:
	paused = value
	PhysicsServer3D.set_active(not value)


func _physics_process(delta: float) -> void:
	if paused:
		return
	for thing in things.duplicate():
		thing.settle(delta)
		if thing.wet_for > 0.0:
			thing.wet_for -= delta
			if thing.wet_for <= 0.0:
				thing.soil_water = 0.0
				thing.dry_out()
		if thing.is_seen():
			_water_rules(thing, delta)
		if thing.is_inside_tree():
			_keep_in_world(thing, delta)
	_since_fire += delta
	if _since_fire >= 0.1:
		_fire_rules(_since_fire)
		_since_fire = 0.0


# --- Fire -------------------------------------------------------------------

func _fire_rules(delta: float) -> void:
	_find_warm_spots(delta)
	water.warm(warm_spots, delta * FIRE_THAWS)
	var small: Array[Vector3] = []
	var big: Array[Vector3] = []
	for blaze in blazes:
		if blaze.is_burning():
			big.append(blaze.global_position)
	for thing in things:
		if not thing.is_seen():
			continue
		if thing.burning >= 0.0:
			(big if thing.facts.stuff == "wood" else small).append(thing.flame_point())
		elif thing.hot > 4.0 or (thing.lit and not thing.facts.has("sheltered")):
			small.append(thing.flame_point())
	for thing in things.duplicate():
		if thing.burning >= 0.0:
			thing.burning += delta * thing.pace()
			if thing.burning >= BURNS_FOR[thing.facts.stuff]:
				_burn_away(thing)
		elif thing.is_seen():
			_warm(thing, small, big, delta)
		if (thing.cold > 0.0 or thing.frozen > 0.0) and thing.is_seen():
			thing.fire_near = _nearest_fire(thing.middle(), thing.half_size() * 0.7)


func _find_warm_spots(delta: float) -> void:
	warm_spots.clear()
	for flame in Flame.all:
		var at := flame.global_position
		warm_spots.append(Vector4(at.x, at.y, at.z, flame.reach()))
	for thing in things:
		if thing.hot > 4.0 and thing.is_seen():
			var at := thing.middle()
			warm_spots.append(Vector4(at.x, at.y, at.z, 0.4 + thing.half_size()))
	for ball in SpellBall.all:
		if ball.warms() > 0.0:
			var at := ball.global_position
			warm_spots.append(Vector4(at.x, at.y, at.z, ball.warms()))
	for n in range(_struck.size() - 1, -1, -1):
		var at: Vector3 = _struck[n][0]
		_struck[n][2] -= delta
		if _struck[n][2] <= 0.0:
			_struck.remove_at(n)
		else:
			warm_spots.append(Vector4(at.x, at.y, at.z, _struck[n][1]))


## It is warm here for this many seconds. That melts ice and frost, and lights nothing.
func warm(at: Vector3, reach: float, seconds: float) -> void:
	_struck.append([at, reach, seconds])


## Which way the nearest fire is from here. The longer, the warmer, up to 1.
func _nearest_fire(at: Vector3, half: float) -> Vector3:
	var best := Vector3.ZERO
	for spot in warm_spots:
		var to := Vector3(spot.x, spot.y, spot.z) - at
		var felt := clampf(1.0 - (to.length() - half) / spot.w, 0.0, 1.0)
		if felt > best.length() and not SpellField.parts(at, at + to):
			best = to.normalized() * felt if to.length() > 0.01 else Vector3.UP * felt
	return best


## How warm it is at a spot, from 0 to 1.
func warmth_at(at: Vector3) -> float:
	return _nearest_fire(at, 0.0).length()


## Beside a flame for long enough, a dry thing catches and a candle lights.
func _warm(thing: Thing, small: Array[Vector3], big: Array[Vector3], delta: float) -> void:
	var stuff: String = thing.facts.stuff
	var wick: bool = thing.facts.has("wick") and not thing.lit and not thing.facts.has("sheltered")
	if thing.afloat or not wick and not BURNS_FOR.has(stuff):
		return
	var at := thing.flame_point() if stuff != "wood" else thing.middle()
	var by_big := big.any(func(flame: Vector3) -> bool: return at.distance_to(flame) < BLAZE_REACH + thing.half_size() * 0.6 and not SpellField.parts(at, flame))
	var reach := FLAME_REACH + (0.1 if thing.id == "paper" else 0.0)
	var by_small := stuff != "wood" and small.any(func(flame: Vector3) -> bool: return at.distance_to(flame) < reach and not SpellField.parts(at, flame))
	if not by_big and not by_small:
		thing.heat = 0.0
	elif thing.cold > 0.0:
		# The frost on it has to go first.
		thing.heat = 0.0
	elif thing.damp > 0.0:
		thing.damp = maxf(thing.damp - delta * 9.0, 0.01)
	elif thing.litres <= 0.05:
		thing.heat += delta
		if thing.heat >= CATCH_AFTER.get(stuff, 1.0):
			if wick:
				thing.light_up()
			else:
				thing.catch_fire()


func _burn_away(thing: Thing) -> void:
	puff(thing.look.global_position, Color("3a3634"))
	burnt_up.emit(thing)
	if thing.is_queued_for_deletion():
		return
	if thing.is_inside_tree():
		remove(thing)
	else:
		Inventory.current.lose(thing)


## Whether a spell cast in this manner may act on a thing. Anything else may.
func _may(manner: Manner, thing: Thing) -> bool:
	if manner == null:
		if thing.is_kept():
			return false
		thing.manner = null
		return true
	return manner.touches(thing)


## Puts heat on a thing: what happens depends on what it is made of.
func heat(thing: Thing, manner: Manner = null) -> void:
	if not _may(manner, thing):
		return
	var top := at_top(thing)
	heated.emit(thing.middle())
	if thing.afloat:
		thing.afloat.burst()
		return
	if thing.frozen > 0.0:
		puff(top, Color("e8eef2"))
		thing.thaw()
	elif thing.facts.has("wick"):
		thing.light_up()
	elif thing.litres > 0.05:
		puff(top, Color("e8eef2"))
		thing.set_water(thing.litres * 0.9)
		thing.hot = STAYS_HOT
	elif thing.cold > 3.0 and thing.burning < 0.0:
		# The frost goes first, and the thing after that.
		puff(top, Color("e8eef2"))
		thing.cold = minf(thing.cold, thing.cold_for * 0.4)
	elif thing.damp > 0.02:
		puff(top, Color("e8eef2"))
		thing.damp = 0.01
	elif BURNS_FOR.has(thing.facts.stuff):
		if thing.burning < 0.0:
			thing.catch_fire()
	elif thing.facts.stuff in METALS:
		thing.heat_up()
	else:
		puff(top, Color("c9ccd0"))
		if thing.id == "slip":
			thing.note = "The clay has baked hard. It's no use for mending now."
			thing.facts.erase("helps")


## Puts heat on a spot. Loose things there feel it too. `kind` is how its flames look, as
## Flame has it.
func heat_spot(at: Vector3, normal: Vector3, stuff: String, manner: Manner = null, size := 1.0, kind := "") -> Blaze:
	for thing in things.duplicate():
		if thing.is_inside_tree() and thing.middle().distance_to(at) < 0.35 and not SpellField.parts(at, thing.middle()):
			heat(thing, manner)
	heated.emit(at)
	if stuff == "ice":
		puff(at, Color("eef3f6"), 0.3)
		water.melt(at, 0.8)
		return null
	if stuff in ["vine", "lamp"]:
		# It has felt it, and burns by itself.
		return null
	if stuff == "water":
		puff(at, Color("e8eef2"))
		puff(at + Vector3.UP * 0.2, Color("ffffff"))
		return null
	if blazes.size() >= Blaze.MOST:
		blazes[0].queue_free()
	var blaze := Blaze.new()
	blaze.stuff = stuff
	blaze.normal = normal
	blaze.manner = manner
	blaze.size = size
	blaze.kind = kind
	blaze.position = at
	add_child(blaze)
	return blaze


## Puts out every fire on or near a spot.
func douse_near(at: Vector3, reach: float, manner: Manner = null) -> void:
	doused.emit(at, reach)
	for blaze in blazes:
		if blaze.is_burning() and blaze.global_position.distance_to(at) < reach and not SpellField.parts(at, blaze.global_position):
			puff(blaze.global_position, Color("e8eef2"))
			blaze.put_out()
	for thing in things:
		if thing.is_inside_tree() and thing.afloat == null and thing.middle().distance_to(at) < reach + thing.half_size() and _may(manner, thing) and not SpellField.parts(at, thing.middle()):
			douse(thing)


## Water over one thing. It gets wet, and any fire on it goes out.
func douse(thing: Thing) -> void:
	thing.wet()
	if (thing.lit or thing.burning >= 0.0) and not thing.facts.has("sheltered"):
		_douse(thing)


# --- Water ------------------------------------------------------------------

func _water_rules(thing: Thing, delta: float) -> void:
	if thing.is_inside_tree():
		_flood_rules(thing)
	if thing.litres <= 0.0 or thing.frozen > 0.0:
		return
	var from := thing.look.global_position
	if thing.leaking:
		thing.dribble += _draw_off(thing, LEAK_RATE * delta)
		if thing.dribble >= Water.DROP_LITRES:
			water.add_drop(from + thing.look.global_basis.x * (float(thing.facts.drum.x) + 0.03) + Vector3.UP * 0.05, Vector3.ZERO, thing.dribble, thing.tint)
			thing.dribble = 0.0
	# Tipped past 60 degrees, it runs out over the rim.
	if thing.is_inside_tree() and thing.afloat == null and thing.global_basis.y.normalized().y < 0.5:
		var spout := thing.global_basis.y.normalized()
		thing.sleeping = false
		thing.dribble += _draw_off(thing, SPILL_RATE * delta)
		if thing.dribble >= Water.DROP_LITRES:
			water.add_drop(from + spout * (float(thing.facts.drum.y) + 0.03) + Vector3.UP * 0.05, spout * 0.8, thing.dribble, thing.tint)
			thing.dribble = 0.0


## Takes up to this much out of a vessel, and says how much there was.
func _draw_off(thing: Thing, amount: float) -> float:
	var taken := minf(amount, thing.litres)
	thing.set_water(thing.litres - taken)
	return taken


## Standing water puts flames out and carries light things along. Whatever has come to rest
## in mud sticks there.
func _flood_rules(thing: Thing) -> void:
	if not thing.freeze and thing.linear_velocity.length() < 0.6 and water.is_mud(thing.global_position):
		thing.stick()
	if not (thing.lit or thing.burning >= 0.0 or thing.mass < 0.01):
		return
	if water.depth_at(thing.global_position) < 0.002:
		return
	if (thing.lit or thing.burning >= 0.0) and not thing.facts.has("sheltered"):
		_douse(thing)
	var flow := water.current_at(thing.global_position)
	if thing.mass < 0.01 and flow.length() > 0.03:
		thing.sleeping = false
		thing.apply_central_force((flow - thing.linear_velocity) * thing.mass * 8.0)


## Water lands on a thing. Returns what it couldn't hold.
func catch_water(thing: Thing, litres: float, manner: Manner = null, tint := Vector2.ZERO) -> float:
	if thing.afloat or not _may(manner, thing):
		return litres
	if thing.facts.has("litres") and thing.global_basis.y.y > 0.6:
		return litres - thing.add_water(litres, tint)
	if thing.facts.has("soil"):
		# The soil drinks what it can hold, and the rest runs off.
		var room := maxf(float(thing.facts.soil) - thing.soil_water, 0.0)
		var drunk := minf(room, litres)
		thing.soil_water += drunk
		thing.soak()
		return litres - drunk
	if litres < Water.DROP_LITRES * 0.5:
		# A drop of melted frost doesn't put anything out. It hisses and is gone.
		if thing.lit or thing.burning >= 0.0 or thing.hot > 0.0:
			return 0.0
		return litres
	if thing.spell_on:
		thing.end_spell()
	thing.wet()
	if thing.hot > 0.0:
		thing.hot = 0.01
		puff(at_top(thing), Color("e8eef2"))
	if (thing.lit or thing.burning >= 0.0) and not thing.facts.has("sheltered"):
		_douse(thing)
	return litres


func _douse(thing: Thing) -> void:
	puff(thing.flame_point(), Color("e8eef2"))
	thing.put_out()


## Cold settles on a spot: fires go out, water sets hard and things get frost on
## them.
func freeze_near(at: Vector3, reach: float, manner: Manner = null) -> void:
	doused.emit(at, reach)
	for blaze in blazes:
		if blaze.is_burning() and blaze.global_position.distance_to(at) < reach and not SpellField.parts(at, blaze.global_position):
			blaze.put_out()
	water.freeze(at, reach, manner.lasts(STAYS_FROZEN) if manner else STAYS_FROZEN)
	for thing in things:
		if thing.is_inside_tree() and thing.afloat == null and thing.middle().distance_to(at) < reach + thing.half_size() * 0.5 and _may(manner, thing) and not SpellField.parts(at, thing.middle()):
			if (thing.lit or thing.burning >= 0.0) and not thing.facts.has("sheltered"):
				_douse(thing)
			thing.chill()


# --- Wind -------------------------------------------------------------------

## One moment of wind blowing towards `heap` over everything near `centre`.
func blow(centre: Vector3, reach: float, heap: Vector3, speed: float, manner: Manner = null) -> void:
	water.push_drops(centre, reach, (heap - centre).normalized() * speed * 0.03)
	blown.emit(centre, reach, (heap - centre).normalized() * speed)
	for thing in things:
		if thing.is_inside_tree() and thing.global_position.distance_to(centre) <= reach and not _is_sheltered(centre, thing.global_position) and (manner == null or manner.touches(thing)):
			var way := heap - thing.global_position
			way.y = 0.0
			_feel_wind(thing, way.normalized() * speed * clampf(way.length() / 0.9, 0.0, 1.0))


## One moment of wind that goes outwards from a spot, and is weaker further off.
func blow_out(centre: Vector3, reach: float, speed: float) -> void:
	water.push_drops(centre, reach, Vector3.UP * speed * 0.02)
	for thing in things:
		if not thing.is_inside_tree():
			continue
		var out := thing.global_position - centre
		if out.length() <= reach and not _is_sheltered(centre, thing.global_position):
			var weaker := 1.0 - 0.4 * out.length() / reach
			out.y = 0.0
			_feel_wind(thing, (out.normalized() if out.length() > 0.02 else Vector3.RIGHT) * speed * weaker)


## One moment of wind along a line, this far to either side of it.
func blow_along(from: Vector3, to: Vector3, wide: float, speed: float) -> void:
	var way := from.direction_to(to)
	water.push_drops((from + to) / 2.0, from.distance_to(to) / 2.0, way * speed * 0.03)
	for thing in things:
		if thing.is_inside_tree() and thing.middle().distance_to(Geometry3D.get_closest_point_to_segment(thing.middle(), from, to)) < wide + thing.half_size() * 0.5:
			_feel_wind(thing, way * speed)


## Whether something moves depends on its weight and the face it shows.
func _feel_wind(thing: Thing, wind: Vector3) -> void:
	thing.damp = minf(thing.damp, 3.0)
	if thing.lit and not thing.facts.has("sheltered") and not thing.is_kept() and thing.fire_kept <= 0.0:
		puff(thing.flame_point() + Vector3.UP * 0.05, Color("c9ccd0"))
		thing.put_out()
	if thing.freeze:
		return
	var pull := wind + Vector3.UP * wind.length() * 0.16 - thing.linear_velocity
	var force := 0.5 * AIR_DENSITY * DRAG * float(thing.facts.area) * pull.length() * pull
	if force.length() > 0.25 * thing.mass:
		thing.sleeping = false
		thing.apply_central_force(force)


func _is_sheltered(from: Vector3, at: Vector3) -> bool:
	return not ray(from + Vector3.UP * 0.4, at + Vector3.UP * 0.1, BARRIER | SHELL).is_empty()


# --- The sea and the ground ---------------------------------------------------

func _keep_in_world(thing: Thing, delta: float) -> void:
	var at := thing.global_position
	if at.y < 0.0 and not thing.sleeping:
		float_in(thing, 0.0)
	if _island == null:
		return
	var ground := _island.height_at(at.x, at.z)
	if at.y < ground - 0.3 and at.y > -20.0 and ground > 0.0:
		thing.global_position.y = ground + 0.05
		thing.linear_velocity = Vector3.ZERO
	# The tide brings lost things back to where they came from.
	thing.adrift = thing.adrift + delta if at.y < 0.1 and ground < -0.3 else 0.0
	if thing.adrift > 8.0 or at.y < -20.0:
		thing.adrift = 0.0
		thing.linear_velocity = Vector3.ZERO
		thing.global_position = thing.home + Vector3.UP * 0.1
		thing.reset_physics_interpolation()


## A thing in water that comes up to this height. Archimedes: the push up equals the weight
## of the water pushed aside.
func float_in(thing: Thing, top: float) -> void:
	var tall := 0.15
	var volume: float = thing.mass / float(DENSITY.get(thing.facts.stuff, 1000.0))
	var push := minf(volume * WATER_DENSITY * clampf((top - thing.global_position.y) / tall, 0.0, 1.0), thing.mass * 3.0) * 9.8
	thing.sleeping = false
	thing.apply_central_force(Vector3.UP * push - thing.linear_velocity * thing.mass * 3.0)


# --- Shared -----------------------------------------------------------------

## What something solid is made of. `body` is a ray's collider.
func stuff_of(body: Object, at: Vector3) -> String:
	if body is Thing:
		return body.facts.stuff
	if body is Furnishings:
		return body.stuff_at(at)
	if body and body.has_meta("stuff"):
		return body.get_meta("stuff")
	if water.is_frozen(at):
		return "ice"
	if body and body.name == "GroundBody":
		return "water" if water.depth_at(at) > 0.004 else _island.stuff_at(at)
	return "stone"


## True if light comes back off what a ray has struck: water, ice, glass, metal and force
## fields.
func is_shiny(hit: Dictionary) -> bool:
	var body: Object = hit.collider
	if hit.has("open_water") or body is SpellField:
		return true
	if body is DoorsAndWindows:
		return (body as DoorsAndWindows).has_glass_at(hit.position)
	if body is Furnishings:
		var piece := (body as Furnishings).piece_at(hit.position)
		return piece != null and piece.facts.stuff in SHINY
	return stuff_of(body, hit.position) in SHINY


## The height of the sea or tarn over a spot, or -1000 where it is dry.
func water_top(at: Vector3) -> float:
	return _island.water_level(at.x, at.z) if _island else -1000.0


## Keeps the sea and the tarn out of a ball of air. A width of 0 lets them back.
func keep_dry(middle: Vector3, wide: float) -> void:
	if _island:
		_island.keep_dry(middle, wide)


func ground_body() -> Node:
	return _island.get_node("GroundBody")


func raised_ground() -> ShaderMaterial:
	return _island.raised_ground()


## Paint to match whatever is underfoot, indoors or out.
func floor_skin(at: Vector3) -> Material:
	var under := ray(at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.5, GROUND)
	if under and under.collider != ground_body():
		var skin := Surface.matching(buildings(), PackedVector3Array([at]), Vector3.UP)
		if skin:
			return skin
	return raised_ground()


func buildings() -> Array[Node]:
	var all: Array[Node] = []
	for part: String in BUILDINGS:
		if has_node("../" + part):
			all.append(get_node("../" + part))
	return all


func at_top(thing: Thing) -> Vector3:
	return thing.middle() + Vector3.UP * thing.half_size() * 0.5


func ray(from: Vector3, to: Vector3, mask: int, past: Array[RID] = []) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask, past))


## What stood here has gone, so whatever rested on it falls.
func stir(at: Vector3, reach: float) -> void:
	for thing in things:
		if thing.is_inside_tree() and thing.global_position.distance_to(at) < reach:
			thing.sleeping = false


## A few puffs of smoke or steam.
func puff(at: Vector3, color: Color, wide := 0.16) -> void:
	add_child(Shapes.smoke(at, color, 6, wide, wide * 3.6, 1.1))


func total(id: String) -> int:
	return things.reduce(func(sum: int, thing: Thing) -> int: return sum + (1 if thing.id == id else 0), 0)
