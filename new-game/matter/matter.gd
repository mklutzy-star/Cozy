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

const AIR_DENSITY := 1.21
## A flat plate facing the wind.
const DRAG := 1.12
const WATER_DENSITY := 1000.0
const SPILL_RATE := 4.0
const LEAK_RATE := 0.1
const SOIL_STAYS_WET := 300.0
const CATCH_AFTER := 1.0
const BURNS_FOR := 3.0
const FLAME_REACH := 0.13
const BURNS := ["paper", "leaf", "thread"]
## Kilograms per cubic metre, for floating.
const DENSITY := {
	"feather": 300.0, "paper": 800.0, "leaf": 500.0, "thread": 900.0, "wood": 600.0, "tallow": 900.0,
	"clay": 1900.0, "iron": 3000.0, "brass": 8500.0,
}

static var current: Matter

var things: Array[Thing] = []
## True while the detective draws: everything waits.
var paused := false: set = _set_paused

var water := Water.new()
var _since_fire := 0.0
@onready var _island: Island = get_node_or_null("../Island")


func _enter_tree() -> void:
	current = self


func _ready() -> void:
	add_child(water)


func _exit_tree() -> void:
	paused = false
	for thing in things:
		if is_instance_valid(thing) and not thing.is_inside_tree():
			thing.queue_free()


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
	var flames: Array[Vector3] = []
	for thing in things:
		if thing.is_seen() and (thing.burning >= 0.0 or (thing.lit and not thing.facts.has("sheltered"))):
			flames.append(thing.flame_point())
	for thing in things.duplicate():
		if thing.burning >= 0.0:
			thing.burning += delta
			if thing.burning >= BURNS_FOR:
				puff(thing.look.global_position, Color("3a3634"))
				if thing.is_inside_tree():
					remove(thing)
				else:
					Inventory.current.lose(thing)
		elif thing.facts.stuff in BURNS and thing.is_seen():
			var hot := false
			for flame in flames:
				hot = hot or thing.look.global_position.distance_to(flame) < FLAME_REACH + (0.1 if thing.id == "paper" else 0.0)
			thing.heat = thing.heat + delta if hot else 0.0
			if thing.heat >= CATCH_AFTER:
				thing.catch_fire()


func kindle(thing: Thing) -> void:
	thing.light_up()


# --- Water ------------------------------------------------------------------

func _water_rules(thing: Thing, delta: float) -> void:
	if thing.is_inside_tree():
		_flood_rules(thing)
	if thing.litres <= 0.0:
		return
	var from := thing.look.global_position
	if thing.leaking:
		thing.dribble += _draw_off(thing, LEAK_RATE * delta)
		if thing.dribble >= Water.DROP_LITRES:
			water.add_drop(from + thing.look.global_basis.x * (float(thing.facts.drum.x) + 0.03) + Vector3.UP * 0.05, Vector3.ZERO, thing.dribble)
			thing.dribble = 0.0
	# Tipped past 60 degrees, it runs out over the rim.
	if thing.is_inside_tree() and thing.global_basis.y.normalized().y < 0.5:
		var spout := thing.global_basis.y.normalized()
		thing.sleeping = false
		thing.dribble += _draw_off(thing, SPILL_RATE * delta)
		if thing.dribble >= Water.DROP_LITRES:
			water.add_drop(from + spout * (float(thing.facts.drum.y) + 0.03) + Vector3.UP * 0.05, spout * 0.8, thing.dribble)
			thing.dribble = 0.0


## Takes up to this much out of a vessel, and says how much there was.
func _draw_off(thing: Thing, amount: float) -> float:
	var taken := minf(amount, thing.litres)
	thing.set_water(thing.litres - taken)
	return taken


## Standing water puts flames out and carries light things along.
func _flood_rules(thing: Thing) -> void:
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
func catch_water(thing: Thing, litres: float) -> float:
	if thing.facts.has("litres") and thing.global_basis.y.y > 0.6:
		return litres - thing.add_water(litres)
	if thing.facts.has("soil"):
		# The soil drinks what it can hold, and the rest runs off.
		var room := maxf(float(thing.facts.soil) - thing.soil_water, 0.0)
		var drunk := minf(room, litres)
		thing.soil_water += drunk
		thing.soak()
		return litres - drunk
	if thing.spell_on:
		thing.end_spell()
	if (thing.lit or thing.burning >= 0.0) and not thing.facts.has("sheltered"):
		_douse(thing)
	return litres


func _douse(thing: Thing) -> void:
	puff(thing.flame_point(), Color("e8eef2"))
	thing.put_out()


# --- Wind -------------------------------------------------------------------

## One moment of wind blowing towards `heap` over everything near `centre`.
## Whether something moves depends on its weight and the face it shows.
func blow(centre: Vector3, reach: float, heap: Vector3, speed: float) -> void:
	water.push_drops(centre, reach, (heap - centre).normalized() * speed * 0.03)
	for thing in things:
		if not thing.is_inside_tree() or thing.freeze:
			continue
		var at := thing.global_position
		if at.distance_to(centre) > reach or _is_sheltered(centre, at):
			continue
		if thing.lit and not thing.facts.has("sheltered"):
			thing.put_out()
			puff(at + Vector3.UP * 0.15, Color("c9ccd0"))
		var way := heap - at
		way.y = 0.0
		var wind := way.normalized() * speed * clampf(way.length() / 0.9, 0.0, 1.0) + Vector3.UP * speed * 0.16
		var pull := wind - thing.linear_velocity
		var force := 0.5 * AIR_DENSITY * DRAG * float(thing.facts.area) * pull.length() * pull
		if force.length() > 0.25 * thing.mass:
			thing.sleeping = false
			thing.apply_central_force(force)


func _is_sheltered(from: Vector3, at: Vector3) -> bool:
	return not ray(from + Vector3.UP * 0.4, at + Vector3.UP * 0.1, BARRIER).is_empty()


# --- The sea and the ground ---------------------------------------------------

func _keep_in_world(thing: Thing, delta: float) -> void:
	var at := thing.global_position
	if at.y < 0.0 and not thing.sleeping:
		# Archimedes: the push up equals the weight of the water pushed aside.
		var tall := 0.15
		var volume: float = thing.mass / float(DENSITY.get(thing.facts.stuff, 1000.0))
		var push := minf(volume * WATER_DENSITY * clampf(-at.y / tall, 0.0, 1.0), thing.mass * 3.0) * 9.8
		thing.apply_central_force(Vector3.UP * push - thing.linear_velocity * thing.mass * 3.0)
	if _island == null:
		return
	var ground := _island.height_at(at.x, at.z)
	if at.y < ground - 0.3 and at.y > -20.0 and ground > 0.0:
		thing.global_position.y = ground + 0.05
		thing.linear_velocity = Vector3.ZERO
	# The tide brings lost things back to the market.
	thing.adrift = thing.adrift + delta if at.y < 0.1 and ground < -0.3 else 0.0
	if thing.adrift > 8.0 or at.y < -20.0:
		thing.adrift = 0.0
		thing.linear_velocity = Vector3.ZERO
		thing.global_position = thing.home + Vector3.UP * 0.1
		thing.reset_physics_interpolation()


# --- Shared -----------------------------------------------------------------

func ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))


## A few flat shapes of smoke or steam.
func puff(at: Vector3, color: Color) -> void:
	add_child(Shapes.burst(at, color, 7, 0.05, 0.35, 0.9, 0.4))


func total(id: String) -> int:
	return things.reduce(func(sum: int, thing: Thing) -> int: return sum + (1 if thing.id == id else 0), 0)
