class_name SpellWave
extends Node3D
## The ring of Area. It runs out over the ground, up steps and down slopes, and everything
## that it passes feels the spell once, as if it had landed on it. Walls and shut doors
## stop it, each part of the ring for itself.

const SPEED := 5.0
## Seconds between two rings of something that stays.
const AGAIN := 2.0
## How many ways it runs, how high over the ground it feels for walls, and how high it can
## climb.
const WAYS := 40
const KNEE := 0.35
const CLIMBS := 1.0
## The share of its water for a thing that it passes, and for one that can hold it.
const SPLASH := 0.06
const FILL := 0.4
## Litres from all of it on the ground, as a share, and in how many drops.
const SPRINKLES := 0.4
const DROPS := 40
## Metres a second that loose things jump when a ball of earth shakes the ground.
const JUMPS := 2.4
## The fires that it leaves on the ground.
const FIRES := 5

## The touch that sent it out, and how far it runs.
var touch: Touch
var reach := 3.0

var _age := 0.0
var _seconds := 1.0
var _out := 0.0
var _tick := 0
## For each way: where it has come to on the ground, how far out that is, and how far it
## can go at all.
var _there := PackedVector3Array()
var _far := PackedFloat32Array()
var _limit := PackedFloat32Array()
## How far up there is room over the middle, so that it can look down on tables.
var _head := 1.6
var _passed: Array[Thing] = []
## The balls of other spells that it has run over.
var _met: Array[SpellBall] = []
var _wicks: Array[Vector3] = []
var _lit: Array[Vector3] = []
var _drops := 0.0
## What it still has to leave on the ground.
var _patches: Array[Callable] = []
var _hoop := MeshInstance3D.new()
var _mesh := ArrayMesh.new()


func _init(sent_by: Touch, how_far: float) -> void:
	touch = sent_by
	reach = how_far


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var matter := Matter.current
	_seconds = reach / SPEED + 0.2
	_out = minf(touch.radius, reach * 0.5)
	for n in WAYS:
		_there.append(global_position)
	_far.resize(WAYS)
	_limit.resize(WAYS)
	_limit.fill(INF)
	var up := matter.ray(global_position + Vector3.UP * 0.1, global_position + Vector3.UP * (_head + 0.2), Matter.GROUND)
	if up:
		_head = maxf(up.position.y - global_position.y - 0.2, KNEE)
	if touch.ball.can("burn"):
		_wicks = Furnishings.wicks(global_position, reach)
	if _puts_out():
		_lit = Furnishings.wicks(global_position, reach, true)
	_hoop.mesh = _mesh
	_hoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hoop.material_override = SpellLook.skin_of_ring(touch.ball)
	_hoop.top_level = true
	add_child(_hoop)
	_hoop.global_transform = Transform3D.IDENTITY
	if touch.ball.can("blow"):
		var gust := Gust.new()
		gust.speed = maxf(touch.much("blow"), Gust.HARD)
		gust.far = reach
		gust.position = global_position + Vector3.UP * 0.25
		get_parent().add_child(gust)
	if _shakes():
		var near := touch.cast.player.global_position.distance_to(global_position)
		touch.cast.player.arm().shake(clampf(0.05 * sqrt(touch.power) * (1.0 - near / (reach + 5.0)), 0.0, 0.12))


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	_tick += 1
	var t := minf(_age / _seconds, 1.0)
	_out = maxf(_out, reach * (1.0 - (1.0 - t) * (1.0 - t)))
	# Half of its ways at a time are plenty.
	for n in range(_tick % 2, WAYS, 2):
		_run_on(n)
	for thing in Matter.current.things:
		if thing.is_inside_tree() and not _passed.has(thing):
			_reach_for(thing)
	_reach_wicks()
	_reach_spells()
	if touch.ball.can("soak"):
		_sprinkle(delta)
	_draw((0.3 + 0.1 * reach) * minf(minf(t * 7.0, (1.0 - t) * 3.0), 1.0))
	if t >= 1.0:
		_hoop.hide()
		_settle()
		set_physics_process(false)
		_do_the_rest()


## Where the ring is now this way, seen from the middle.
func _way(n: int) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, TAU * n / WAYS)


## One part of the ring goes on over the ground, over low things too, until it meets a wall.
func _run_on(n: int) -> void:
	var step := _out - _far[n]
	if _limit[n] < INF or step < 0.02:
		return
	var matter := Matter.current
	var from := _there[n]
	for high: float in [KNEE, CLIMBS]:
		var over := from + Vector3.UP * high
		if matter.ray(over, over + _way(n) * (step + 0.05), Matter.GROUND | Matter.BARRIER):
			continue
		var on := over + _way(n) * step
		var under := matter.ray(on, on + Vector3.DOWN * (high + CLIMBS), Matter.GROUND)
		var level := matter.water_top(on)
		if under.is_empty() and level < on.y - high - CLIMBS:
			break
		_there[n] = Vector3(on.x, maxf(under.position.y if under else level, level), on.z)
		_far[n] = _out
		return
	_limit[n] = _far[n]


## True if nothing stands between the middle and there. It looks from low down, and from
## high enough to see on to a table.
func _finds(there: Vector3) -> bool:
	for high: float in [KNEE, _head]:
		if Matter.current.ray(global_position + Vector3.UP * high, there, Matter.GROUND).is_empty():
			return true
	return false


func _reach_for(thing: Thing) -> void:
	var middle := thing.middle()
	var off := middle - global_position
	var away := Vector2(off.x, off.z).length()
	if away - thing.half_size() * 0.5 > _out:
		return
	_passed.append(thing)
	var level := _there[posmod(roundi(atan2(-off.x, -off.z) / TAU * WAYS), WAYS)].y
	if absf(middle.y - level) > 2.0 or thing == touch.body or not _finds(middle):
		return
	var out := Vector3(off.x, 0, off.z).normalized()
	var one := touch.at_thing(thing, out * SPEED)
	one.share = FILL if thing.facts.has("litres") else SPLASH
	one.go()
	if touch.ball.can("door"):
		var door := SpellDoor.nearest(touch.cast, middle)
		if door:
			door.call_in(thing)
	if touch.ball.can("grow") and thing.facts.has("soil") and not thing.bloomed:
		one.wake(thing)
	if _shakes() and not thing.freeze:
		thing.sleeping = false
		thing.apply_central_impulse((Vector3.UP + out * 0.3) * thing.mass * minf(JUMPS * sqrt(touch.much("land") / 15.0), 6.0))
		thing.apply_torque_impulse(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * thing.mass * thing.half_size() * 0.3)


## What it runs over of another spell takes in what the ring is made of: it melts a wall
## of ice, or freezes a wall of water. More of what a spell has already changes nothing.
## Two in a tick, so that a whole wall doesn't change in one moment.
func _reach_spells() -> void:
	var left := 2
	for other in SpellBall.all:
		if left == 0:
			break
		if other.cast == touch.cast or _met.has(other) or not other.is_there() or other.group.how == "hand" or other.ball.holds(touch.ball):
			continue
		var off := other.global_position - global_position
		if Vector2(off.x, off.z).length() > _out + other.radius or off.y > _head + other.radius or off.y < -other.radius - CLIMBS:
			continue
		_met.append(other)
		if _comes_to(other):
			left -= 1
			other.mix(touch.ball, touch.power)


## True if nothing stands between the middle and that ball but the wall that it is a piece of.
func _comes_to(other: SpellBall) -> bool:
	for high: float in [KNEE, _head]:
		var hit := Matter.current.ray(global_position + Vector3.UP * high, other.global_position, Matter.GROUND)
		if hit.is_empty() or hit.collider == other.wall:
			return true
	return false


func _shakes() -> bool:
	return touch.ball.can("land") and not touch.ball.can("dust") and not touch.ball.can("mud")


func _puts_out() -> bool:
	return touch.ball.can("soak") or touch.ball.can("hide") and not touch.ball.can("burn")


## The candles and lamps that belong to a house.
func _reach_wicks() -> void:
	for wick: Vector3 in _wicks.duplicate():
		if global_position.distance_to(wick) < _out:
			_wicks.erase(wick)
			if _finds(wick):
				Matter.current.heated.emit(wick)
	for wick: Vector3 in _lit.duplicate():
		if global_position.distance_to(wick) < _out:
			_lit.erase(wick)
			if _finds(wick):
				Matter.current.doused.emit(wick, 0.1)
	if _puts_out():
		for blaze: Blaze in Matter.current.blazes.duplicate():
			if blaze.is_burning() and blaze.global_position.distance_to(global_position) < _out and _finds(blaze.global_position + Vector3.UP * 0.1):
				Matter.current.puff(blaze.global_position, Color("e8eef2"))
				blaze.put_out()


## Drops fall off the ring all along the way.
func _sprinkle(delta: float) -> void:
	_drops += DROPS * delta / _seconds
	while _drops >= 1.0:
		_drops -= 1.0
		var n := randi() % WAYS
		if _limit[n] == INF:
			Matter.current.water.add_drop(_there[n] + Vector3.UP * 0.2, _way(n) * randf_range(0.5, 2.0) + Vector3.UP * randf_range(0.4, 1.4), touch.much("soak") * SPRINKLES / DROPS)


## One patch in each moment is enough.
func _do_the_rest() -> void:
	for patch in _patches:
		patch.call()
		await get_tree().physics_frame
	queue_free()


## What it leaves on the ground once it has run out. The rest comes up round the middle.
func _settle() -> void:
	var ball := touch.ball
	if not touch.first:
		return
	if ball.can("burn"):
		for n in FIRES:
			_leave((n + randf_range(-0.3, 0.3)) / FIRES, randf_range(0.45, 0.9), func(there: Touch) -> void: Matter.current.heat_spot(there.at, there.normal, there.stuff, 1.0, touch.fire_kind()))
	if ball.can("mud"):
		for n in Touch.PATCHES:
			_leave(float(n) / Touch.PATCHES, 0.45 if n % 2 else 0.85, func(there: Touch) -> void: there.slop(Touch.PATCH))
	if ball.can("grow") and reach > Growth.WIDEST:
		for n in 6:
			_leave(n / 6.0, 0.72, func(there: Touch) -> void: there.plant(reach * 0.4))


## Does something on the ground this way, this far out as a share.
func _leave(way: float, out: float, what: Callable) -> void:
	var n := posmod(roundi(way * WAYS), WAYS)
	var far := minf(_far[n] - 0.1, reach) * out
	var from := global_position + _way(n) * far
	from.y = lerpf(global_position.y, _there[n].y, out) + 0.6
	var ground := Matter.current.ray(from, from + Vector3.DOWN * 2.0, Matter.GROUND)
	if ground and far > 0.2:
		_patches.append(what.bind(touch.at_ground(ground)))


## A strip that stands on the ground all round. It dies down where a wall has stopped it.
func _draw(high: float) -> void:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	for k in WAYS + 1:
		var n := k % WAYS
		var out := minf(_out, _limit[n])
		var foot := Vector3(global_position.x, _there[n].y, global_position.z) + _way(n) * out
		var tall := high * clampf(1.0 - (_out - out) * 1.6, 0.0, 1.0) + 0.005
		points.append(foot)
		points.append(foot + Vector3.UP * tall + _way(n) * tall * 0.2)
		uvs.append(Vector2(float(k) / WAYS, 0.0))
		uvs.append(Vector2(float(k) / WAYS, 1.0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	_hoop.set_instance_shader_parameter("wide", _out)
