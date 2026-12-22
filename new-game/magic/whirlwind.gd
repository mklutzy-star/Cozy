class_name Whirlwind
extends Node3D
## A small whirlwind that goes where the crosshair points. It carries loose
## things round with it, and the detective too if they walk into it: then the
## left thumb drives it. It takes up what it passes over, so it can become a
## whirl of fire, water or snow.

const STAYS := 22.0
const SPEED := 3.6
const TALL := 2.5
const WIDE := 0.95
## The heaviest thing it can lift, in kilograms.
const LIFTS := 5.0
const MOST := 14
## How far from the detective the crosshair can send it.
const LEASH := 18.0
## Seconds it keeps the fire, water or frost it took up.
const KEEPS := 7.0
## How high it carries the detective.
const RIDE := 1.75

static var current: Whirlwind

var player: Player
var spell: LastingSpell
## A stronger spell makes a larger one.
var size := 1.0
## True while the detective is up in it.
var riding := false

## What it carries, besides dust: "", "fire", "water" or "ice".
var _has := ""
var _keeps := 0.0
var _speed := Vector3.ZERO
var _goal := Vector3.ZERO
## From 0 to 1. Everything in it rises and sinks with this.
var _strength := 0.0
var _stuff := "stone"
var _over_water := false
var _slope := Vector3.UP
var _since_look := 0.0
var _since_work := 0.0
var _since_fire := 0.0
## Seconds before it will carry the detective again, and seconds it still has to
## come and fetch them.
var _let_go := 0.0
var _coming := 0.0
## Things it carries: how far round, up and out each one is, and what it could
## bump into before.
var _held: Dictionary[Thing, Dictionary] = {}
## True while it does something itself, so that it doesn't answer to it.
var _working := false
var _shape: Whirl
var _dust: CPUParticles3D
var _spray: CPUParticles3D
var _embers: CPUParticles3D
var _light := OmniLight3D.new()


func _ready() -> void:
	if current and is_instance_valid(current.spell):
		current.spell.stop()
	current = self
	_goal = global_position
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_look_below()
	_shape = Whirl.new(_has if _has else _stuff)
	_shape.tall = TALL * size
	_shape.wide = WIDE * size
	add_child(_shape)
	_dust = Shapes.smoke(Vector3.UP * 0.12, Color.WHITE, 14, 0.42, 0.35, 0.9)
	_dust.emission_sphere_radius = 0.35
	_dust.tangential_accel_min = 5.0
	_dust.tangential_accel_max = 8.0
	_dust.spread = 90.0
	_spray = Shapes.sparks(Vector3.UP * 1.3, Color("d8f2ff"), 34, 2.6, 0.8, 0.05, 7.0)
	_spray.emission_sphere_radius = 0.8
	_embers = Shapes.embers(1.0)
	_embers.emission_sphere_radius = 0.6
	for bits: CPUParticles3D in [_dust, _spray, _embers]:
		bits.one_shot = false
		bits.explosiveness = 0.0
		add_child(bits)
	_light.light_color = Flame.LIGHT
	_light.omni_range = 8.0
	_light.position.y = 1.2
	add_child(_light)
	_paint(0.0)
	reset_physics_interpolation()
	Matter.current.heated.connect(_on_heated)
	Matter.current.doused.connect(_on_doused)
	Matter.current.blown.connect(_on_blown)


func _exit_tree() -> void:
	for thing: Variant in _held.keys():
		_put_down(thing)
	if current == self:
		current = null


## False once it burns: too hot to ride.
func can_be_ridden() -> bool:
	return not riding and _has != "fire" and is_instance_valid(spell)


## Comes to pick the detective up.
func fetch() -> void:
	_coming = 8.0
	_let_go = 0.0


func step_off() -> void:
	riding = false
	_let_go = 2.5
	player.velocity += player.facing() * 3.0


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	var ending := not is_instance_valid(spell) or spell.left() < 1.3
	_strength = move_toward(_strength, 0.0 if ending else 1.0, delta / (1.2 if ending else 0.7))
	if ending and _strength <= 0.0:
		add_child(Shapes.dust_ring(Vector3.UP * 0.1, _shape.tones[1], 1.0, 14))
		set_physics_process(false)
		_dust.emitting = false
		_spray.visible = false
		_embers.visible = false
		riding = false
		for thing: Variant in _held.keys():
			_put_down(thing)
		if current == self:
			current = null
		await get_tree().create_timer(1.2).timeout
		queue_free()
		return
	_move(delta)
	_since_look += delta
	if _since_look > 0.15:
		_since_look = 0.0
		_look_below()
		_gather()
	_carry(delta)
	_carry_detective(delta)
	_keeps -= delta
	if _keeps <= 0.0:
		_has = ""
	_since_work += delta
	_since_fire += _speed.length() * delta
	if _since_work > 0.25:
		_since_work = 0.0
		_working = true
		_work()
		_working = false
	_paint(delta)


# --- Going about ------------------------------------------------------------------

func _move(delta: float) -> void:
	var want := Vector3.ZERO
	if riding:
		var stick := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back") if not player.busy else Vector2.ZERO
		want = player.way_of(stick) * SPEED * 1.35 * minf(stick.length() * 1.2, 1.0)
	else:
		_coming -= delta
		if _coming > 0.0:
			_goal = player.global_position
		elif not player.busy and not player.aiming:
			var aim := Aim.from(player)
			var flat := Vector3(aim.point.x - aim.feet.x, 0, aim.point.z - aim.feet.z)
			_goal = aim.feet + flat.limit_length(LEASH)
		var way := _goal - global_position
		way.y = 0.0
		want = way.limit_length(1.0) * SPEED * (2.0 if _coming > 0.0 else 1.0)
	_speed = _speed.move_toward(want, delta * 8.0)
	for high: float in [0.45, 1.3]:
		var from := global_position + Vector3.UP * high
		var wall := Matter.current.ray(from, from + _speed.normalized() * (0.5 + _speed.length() * delta), Matter.GROUND | Matter.BARRIER)
		if wall and absf(wall.normal.y) < 0.5:
			_speed = _speed.slide(Vector3(wall.normal.x, 0, wall.normal.z).normalized())
	global_position += _speed * delta
	var below := Matter.current.ray(global_position + Vector3.UP * 1.4, global_position + Vector3.DOWN * 14.0, Matter.GROUND)
	var level := Matter.current.water_top(global_position)
	var top: float = below.position.y if below else level
	_over_water = level > top + 0.03
	top = maxf(top, level)
	_slope = Vector3.UP if _over_water or below.is_empty() else below.normal
	if top > -100.0:
		global_position.y = move_toward(global_position.y, top, delta * (10.0 if top > global_position.y else 5.0))


## What is under it, and any fire close by.
func _look_below() -> void:
	var at := global_position
	var below := Matter.current.ray(at + Vector3.UP * 0.6, at + Vector3.DOWN * 1.0, Matter.GROUND)
	_stuff = "water" if _over_water else (Matter.current.stuff_of(below.collider, at) if below else _stuff)
	if Frost.slippery(at):
		_stuff = "ice"
	if _stuff in ["water", "ice"]:
		_take_up(_stuff)
	for blaze in Matter.current.blazes:
		if blaze.is_burning() and blaze.global_position.distance_to(at) < 1.0:
			_take_up("fire")
			return


func _take_up(what: String) -> void:
	if _has and (_has == "fire") != (what == "fire"):
		# Fire meets water: all it leaves is steam.
		for n in 3:
			Matter.current.puff(global_position + Vector3.UP * (0.4 + 0.8 * n), Color("eef3f6"), 0.5)
		_has = ""
		_keeps = 0.0
		return
	if _has != what:
		get_parent().add_child(Shapes.flash(global_position + Vector3.UP, Whirl.TONES[what][1], 2.0, 6.0, 0.5))
	_has = what
	_keeps = KEEPS


func _on_heated(at: Vector3) -> void:
	if not _working and at.distance_to(global_position) < 1.3:
		_take_up("fire")


func _on_doused(at: Vector3, reach: float) -> void:
	if not _working and at.distance_to(global_position) < reach + 0.6:
		_take_up("water")


func _on_blown(centre: Vector3, reach: float, wind: Vector3) -> void:
	if centre.distance_to(global_position) < reach:
		_speed = (_speed + wind * 0.05).limit_length(9.0)


func _manner() -> Manner:
	return spell.manner if is_instance_valid(spell) else null


## What it does to the places it passes.
func _work() -> void:
	match _has:
		"fire":
			if _since_fire > 1.5 and _stuff in ["soil", "wood"]:
				_since_fire = 0.0
				var blaze := Matter.current.heat_spot(global_position, _slope, _stuff, _manner())
				if blaze:
					blaze.creeps = 0
			for thing: Variant in _held.keys():
				if is_instance_valid(thing) and thing.is_inside_tree() and not _held[thing].has("heated"):
					_held[thing].heated = true
					Matter.current.heat(thing, _manner())
		"water":
			Matter.current.douse_near(global_position + Vector3.UP * 0.4, 1.3 * size, _manner())
			for n in 2:
				var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
				Matter.current.water.add_drop(global_position + out * 0.9 + Vector3.UP * randf_range(0.8, 2.0), out * 1.6 + Vector3.UP, 0.012)
		"ice":
			Matter.current.freeze_near(global_position, 0.8 * size, _manner())


# --- What it carries -----------------------------------------------------------------

func _gather() -> void:
	for thing in Matter.current.things:
		if _held.size() >= MOST:
			return
		if _held.has(thing) or not thing.is_inside_tree() or thing.freeze or thing.mass > LIFTS * size * size and thing.afloat == null:
			continue
		var off := thing.global_position - global_position
		if Vector2(off.x, off.z).length() > WIDE * 1.4 * size or off.y < -0.5 or off.y > TALL * size:
			continue
		if _manner() and not _manner().touches(thing):
			continue
		if thing.lit and not thing.facts.has("sheltered") and _has != "fire":
			thing.put_out()
			Matter.current.puff(thing.middle(), Color("c9ccd0"))
		var heavy := clampf(thing.mass / LIFTS, 0.0, 1.0)
		_held[thing] = {turn = atan2(off.z, off.x), up = maxf(off.y, 0.1), high = randf_range(0.7, 2.1) * (1.0 - heavy * 0.55) * size,
			out = randf_range(0.55, 0.95) * size, fast = randf_range(5.0, 7.0) / (1.0 + heavy * 1.2), layer = thing.collision_layer, mask = thing.collision_mask}
		# They pass each other, and the detective, without knocking.
		thing.collision_layer = 0
		thing.collision_mask = Matter.GROUND | Matter.BARRIER


func _carry(delta: float) -> void:
	for thing: Variant in _held.keys():
		if not is_instance_valid(thing) or not thing.is_inside_tree() or thing.freeze:
			_put_down(thing)
			continue
		var place := _held[thing]
		place.turn += place.fast * delta
		place.up = move_toward(place.up, place.high * _strength + 0.05, delta * 2.2)
		var way := Vector3(cos(place.turn), 0, sin(place.turn))
		var goal: Vector3 = global_position + way * place.out * lerpf(0.55, 1.0, place.up / TALL) + Vector3.UP * (place.up - thing.half_size() * 0.3)
		var pull: Vector3 = goal - thing.global_position
		if pull.length() > 2.6:
			_put_down(thing)
			continue
		thing.sleeping = false
		thing.linear_velocity = thing.linear_velocity.lerp((pull * 9.0 + _speed).limit_length(14.0), minf(delta * 12.0, 1.0))
		thing.angular_velocity = thing.angular_velocity.lerp(Vector3(1.0, 5.0, 0.6) * (0.4 + _strength), delta * 3.0)


## Lets it go where it is. It might have been taken or burnt.
func _put_down(thing: Variant) -> void:
	if is_instance_valid(thing):
		thing.collision_layer = _held[thing].layer
		thing.collision_mask = _held[thing].mask
		if thing.is_inside_tree():
			thing.linear_velocity = thing.linear_velocity.limit_length(1.5)
	_held.erase(thing)


func _carry_detective(delta: float) -> void:
	_let_go -= delta
	var off := player.global_position - global_position
	var aside := Vector2(off.x, off.z).length()
	if riding and (_has == "fire" or aside > 1.6 or player.busy and _strength < 0.5):
		if _has == "fire":
			_let_go = 2.5
			player.velocity += Vector3(off.x, 0, off.z).normalized() * 4.0
		riding = false
	elif not riding and _let_go <= 0.0 and _has != "fire" and _strength > 0.8 and aside < 0.6 and off.y > -0.8 and off.y < TALL:
		riding = true
		_coming = 0.0
	if not riding:
		return
	player.carried = _speed - Vector3(off.x, 0, off.z) * 5.0
	player.lift(clampf((RIDE * _strength + 0.12 * sin(Time.get_ticks_msec() * 0.004) - off.y) * 4.0, -2.0, 4.0))
	player.model.stir = 0.6


# --- How it looks ---------------------------------------------------------------------

func _paint(delta: float) -> void:
	_shape.turn_into(_has if _has else _stuff, minf(delta * 5.0, 1.0))
	_shape.bend(_speed)
	_shape.grow(_strength)
	_dust.color = _shape.tones[1]
	_spray.visible = _has == "water"
	_embers.visible = _has == "fire"
	_light.visible = _has == "fire"
	_light.light_energy = (1.6 + 0.3 * sin(Time.get_ticks_msec() * 0.021)) * _strength
