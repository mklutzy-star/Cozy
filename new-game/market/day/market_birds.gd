class_name MarketBirds
extends Node3D
## Pigeons that eat what falls in the market and fly up when somebody runs at them or the
## bell rings, and the kite that circles over the square and now and then takes a pie.

const PARTS := preload("res://market/day/market_day.glb")
const FEATHERS := preload("res://market/day/birds.gdshader")
const MANY := 30
## Where they eat, one place after another. Each is free of stalls and of the ways to doors.
const EATS: Array[Vector2] = [Vector2(286.4, -9.4), Vector2(289.0, -19.3), Vector2(287.4, -30.6), Vector2(296.5, -30.0), Vector2(303.0, -6.0)]
## Where they sleep: along the top of the Guildhall's roof, on both sides of its turret.
const ROOST := Vector3(250.5, 27.5, -43.0)
const ALONG_ROOF := Vector3(0.447, 0.0, -0.894)
const ON_ROOF := -1
const DOWN_AT := 6.0
const HOME_AT := 17.75
## Somebody this near puts them up: running, and walking right through them.
const FEARS_RUNNING := 4.0
const FEARS_WALKING := 1.3
const FASTER_THAN := 3.2
## Metres a second in the air.
const FLIES := 8.5
const RINGS: Array[float] = [10.0, 11.0, 14.0]
const SIZE := 1.12
## The kite's round over the square: how high, how wide and how many seconds.
const KITE_HIGH := 13.0
const KITE_WIDE := 15.0
const KITE_ROUND := 17.0
## On market day it takes a pie at this hour. As long as the game has no time of its own, it
## does so every so many seconds.
const DIVES_AT := 13.083
const DIVES_EVERY := 95.0
## Seconds that a dive takes, and that the pie hangs in its claws.
const DIVE := 5.0
const CARRIES := 9.5

@export var island: Island
@export var player: Player
@export var market: MarketDay

## True while the pigeons are in the air.
var aloft := false

var _flock := MultiMesh.new()
var _drawn := MultiMeshInstance3D.new()
var _kite := MeshInstance3D.new()
var _pie := MeshInstance3D.new()
var _skin := ShaderMaterial.new()
var _kite_skin := ShaderMaterial.new()
## Where each pigeon stands, which way it looks, how far behind the first it flies, and
## where it came from.
var _at: Array[Vector3] = []
var _turn: PackedFloat32Array = []
var _late: PackedFloat32Array = []
var _from: Array[Vector3] = []
var _place := ON_ROOF
var _way := Curve3D.new()
var _gone := 0.0
var _kite_time := 0.0
## Seconds since the kite began to dive, or less than 0.
var _dived := -1.0
var _hour_before := 0.0
## Seconds since the time of day last moved.
var _time_stands := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	# They move every frame, not every tick, so there is nothing to smooth between ticks.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.seed = 5
	var model := PARTS.instantiate()
	var picture := _mesh_of(model, "bird-pigeon").surface_get_material(0) as BaseMaterial3D
	for skin: ShaderMaterial in [_skin, _kite_skin]:
		skin.shader = FEATHERS
		skin.set_shader_parameter("picture", picture.albedo_texture)
	_kite_skin.set_shader_parameter("beats", 7.0)
	_flock.transform_format = MultiMesh.TRANSFORM_3D
	_flock.use_colors = true
	_flock.use_custom_data = true
	_flock.mesh = _mesh_of(model, "bird-pigeon")
	_flock.instance_count = MANY
	_drawn.multimesh = _flock
	_drawn.material_override = _skin
	_drawn.visibility_range_end = 60.0
	add_child(_drawn)
	_kite.mesh = _mesh_of(model, "bird-kite")
	_kite.material_override = _kite_skin
	add_child(_kite)
	_pie.mesh = _mesh_of(model, "bird-pie")
	_kite.add_child(_pie)
	_pie.hide()
	model.free()
	for n in MANY:
		var tone := _rng.randf_range(0.82, 1.08)
		var coat := Color(tone, tone, tone)
		if n % 7 == 5: # Some are nearly white, and some red.
			coat = Color(1.5, 1.46, 1.4)
		elif n % 7 == 6:
			coat = Color(1.05, 0.8, 0.66)
		_flock.set_instance_color(n, coat)
		_late.append(_rng.randf_range(0.0, 7.0))
	_choose(0 if _by_day() else ON_ROOF)
	for n in MANY:
		_stand(n)
	_hour_before = market.hours


func _process(delta: float) -> void:
	_time_stands = 0.0 if market.hours != _hour_before else _time_stands + delta
	if aloft:
		_fly(delta)
	elif _by_day() == (_place == ON_ROOF):
		_fly_to(_rng.randi() % EATS.size() if _by_day() else ON_ROOF)
	elif _by_day() and (_is_near() or market.day == "saturday" and RINGS.any(_struck)):
		fly_up()
	_circle(delta)
	_hour_before = market.hours


## Sends the pigeons up, once round the cross and down in another place.
func fly_up() -> void:
	if not aloft and _place != ON_ROOF:
		_fly_to((_place + _rng.randi_range(1, EATS.size() - 1)) % EATS.size())


func _mesh_of(model: Node, part: String) -> Mesh:
	return (model.find_child(part, true, false) as MeshInstance3D).mesh


func _by_day() -> bool:
	return market.hours >= DOWN_AT and market.hours < HOME_AT


## True in the frame in which it has become this hour.
func _struck(hour: float) -> bool:
	return _hour_before < hour and market.hours >= hour and market.hours - _hour_before < 0.5


# --- The pigeons --------------------------------------------------------------------------

## Whether somebody runs at them, or walks right through them.
func _is_near() -> bool:
	var fast := Vector2(player.velocity.x, player.velocity.z).length()
	if fast < 0.3:
		return false
	var fears := FEARS_RUNNING if fast > FASTER_THAN else FEARS_WALKING
	return _at.any(func(at: Vector3) -> bool: return at.distance_squared_to(player.global_position) < fears * fears)


## Gives every pigeon a spot of its own round one of the places, or on the roof.
func _choose(place: int) -> void:
	_place = place
	_at.clear()
	_turn.clear()
	for n in MANY:
		if place == ON_ROOF:
			var out := 2.9 + 0.46 * floorf(n / 2.0) + _rng.randf_range(-0.12, 0.12)
			_at.append(ROOST + ALONG_ROOF * (out if n % 2 else -out))
			# Most of them look over the square.
			_turn.append(atan2(-ALONG_ROOF.z, ALONG_ROOF.x) + _rng.randf_range(-0.4, 0.4) + (PI if n % 6 == 0 else 0.0))
			continue
		var off := Vector2.from_angle(_rng.randf() * TAU) * 1.9 * _rng.randf() ** 0.7
		var on := EATS[place] + off * Vector2(1.4, 1.0)
		_at.append(Vector3(on.x, island.height_at(on.x, on.y), on.y))
		_turn.append(_rng.randf() * TAU)


func _middle() -> Vector3:
	return ROOST if _place == ON_ROOF else Vector3(EATS[_place].x, island.height_at(EATS[_place].x, EATS[_place].y), EATS[_place].y)


func _stand(n: int) -> void:
	_flock.set_instance_transform(n, Transform3D(Basis(Vector3.UP, _turn[n]).scaled(Vector3.ONE * SIZE), _at[n]))
	_flock.set_instance_custom_data(n, Color(0.0, 0.0, n * 2.4, 1.0 if n % 5 and _place != ON_ROOF else 0.0))


func _fly_to(place: int) -> void:
	aloft = true
	_gone = 0.0
	_from = _at.duplicate()
	var start := _middle()
	_choose(place)
	var end := _middle()
	_way.clear_points()
	_way.add_point(start, Vector3.ZERO, Vector3(0.0, 3.0, 0.0))
	var cross := Vector3(290.0, island.height_at(290.0, -25.0), -25.0)
	var turn := atan2(start.x - cross.x, start.z - cross.z)
	for n in 5:
		var angle := turn + TAU * (0.16 + 0.17 * n)
		var out := Vector3(sin(angle), 0.0, cos(angle)) * 13.0
		var along := Vector3(cos(angle), 0.0, -sin(angle)) * 5.0
		_way.add_point(cross + out + Vector3.UP * (6.5 + 2.0 * sin(n * 1.3)), -along, along)
	_way.add_point(end, Vector3(0.0, 4.0, 0.0), Vector3.ZERO)
	# As a bird of the flock is drawn wherever its transform says, the box has to hold the whole flight.
	_drawn.custom_aabb = AABB(Vector3(238, 5, -62), Vector3(76, 28, 62))


func _fly(delta: float) -> void:
	_gone += delta
	var length := _way.get_baked_length()
	var down := 0
	for n in MANY:
		var gone := (_gone - _late[n] * 0.12) * FLIES
		if gone <= 0.0:
			_flock.set_instance_transform(n, Transform3D(Basis(Vector3.UP, _turn[n]).scaled(Vector3.ONE * SIZE), _from[n]))
			continue
		if gone >= length:
			_stand(n)
			down += 1
			continue
		var on := _along(n, gone, length)
		var ahead := _along(n, minf(gone + 0.6, length), length) - on
		var facing := Basis.looking_at(-ahead.normalized()) if Vector2(ahead.x, ahead.z).length() > 0.05 else Basis(Vector3.UP, _turn[n])
		_flock.set_instance_transform(n, Transform3D(facing.scaled(Vector3.ONE * SIZE), on))
		# They glide now and then, and beat hard to rise and to land.
		var hard := 1.0 if gone < 14.0 or length - gone < 7.0 else clampf(0.6 + sin(_gone * 1.7 + n), 0.0, 1.0)
		_flock.set_instance_custom_data(n, Color(1.0, hard, n * 2.4, 0.0))
	if down == MANY:
		aloft = false
		_drawn.custom_aabb = AABB()


## Where a pigeon is that has flown so far: loosely beside the others on the way, and from its
## own spot to its own spot at the ends.
func _along(n: int, gone: float, length: float) -> Vector3:
	var loose := Vector3(sin(n * 2.4), 0.6 * sin(n * 1.7), cos(n * 2.4)) * (1.0 + 0.35 * (n % 5))
	var leaves := smoothstep(0.0, 9.0, gone)
	var lands := smoothstep(length - 9.0, length, gone)
	return _way.sample_baked(gone, true) + (_from[n] - _way.get_point_position(0)) * (1.0 - leaves) + loose * leaves * (1.0 - lands) \
			+ (_at[n] - _way.get_point_position(_way.point_count - 1)) * lands


# --- The kite -----------------------------------------------------------------------------

func _circle(delta: float) -> void:
	_kite.visible = market.hours > 6.2 and market.hours < 17.0
	if not _kite.visible:
		_dived = -1.0
		return
	_kite_time += delta
	if _dived >= 0.0:
		_dived = _dived + delta if _dived < CARRIES else -1.0
	elif market.is_out("stall_pies-goods") and (_struck(DIVES_AT) or _time_stands > DIVES_EVERY and fmod(_time_stands, DIVES_EVERY) < delta):
		_dived = 0.0
	_kite.transform = _kite_at(TAU * _kite_time / KITE_ROUND)
	_pie.visible = _dived > DIVE * 0.5


## Where it is on its round, or on its way down to the pie stall and up again.
func _kite_at(angle: float) -> Transform3D:
	var on := _round(angle)
	var ahead := _round(angle + 0.06) - on
	var beat := clampf(sin(_kite_time * 0.7) * 3.0 - 2.2, 0.0, 0.7)
	if _dived >= 0.0 and _dived < DIVE:
		var stall := market.place("stall_pies") * Vector3(0.0, 1.45, 1.1)
		var low := sin(PI * _dived / DIVE) ** 2.0
		var next := sin(PI * minf(_dived + 0.1, DIVE) / DIVE) ** 2.0
		ahead = _round(angle + 0.04).lerp(stall, next) - on.lerp(stall, low)
		on = on.lerp(stall, low)
		beat = 0.8 if _dived > DIVE * 0.5 else 0.0
	_kite_skin.set_shader_parameter("pose", Vector4(1.0, beat, 0.0, 0.0))
	return Transform3D((Basis.looking_at(-ahead.normalized()) * Basis(Vector3.BACK, 0.35)).scaled(Vector3.ONE * 1.5), on)


func _round(angle: float) -> Vector3:
	return Vector3(290.0 + sin(angle) * KITE_WIDE, 9.2 + KITE_HIGH + 1.2 * sin(angle * 0.5), -26.0 + cos(angle) * KITE_WIDE)
