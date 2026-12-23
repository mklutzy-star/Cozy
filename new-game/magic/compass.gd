class_name Compass
extends Node3D
## A needle over a magnet stone that hangs in the air. It swings round to the nearest iron
## that nobody can see, a little too far at first, and the stone turns after it. A line shows
## the way for a while. When the iron is moved, the needle follows.

const LONG := 0.92
const WIDE := 0.15
const RIDGE := 0.045
## How far it hangs over the stone.
const OVER := 0.1
## It swings like a weight on a spring: this stiff, and this much of it lost.
const STIFF := 29.0
const LOSES := 3.4
const PUSH := 5.0
## The stone comes after it by this share of the way each second.
const FOLLOWS := 1.7
## With nothing to find it goes round and round, in radians a second.
const WANDERS := 0.9
const LOOKS_EVERY := 1.0
## The line comes once it has settled, and is no longer than this, in metres.
const LINE_AFTER := 1.1
const LINE_LONG := 6.0
const LINE_STAYS := 9.0
## The iron has gone somewhere else when it is this far from where it was.
const ELSEWHERE := 1.5

var stone: Afloat
var spell: LastingSpell
var hud: Node
var needs := "iron"

var _needle: MeshInstance3D
var _yaw := 0.0
var _speed := 0.0
var _since := 0.0
var _to := Vector3.INF
var _line: Flecks
var _going := false


## Puts a needle on a stone that hangs in the air. One that has it already looks again.
static func put_on(one: Afloat, spot: Acts.Spot, seeks: String, clock: LastingSpell) -> Compass:
	for child in one.get_children():
		if child is Compass:
			clock.take_over(child, (child as Compass).spell, (child as Compass).finish)
			(child as Compass).spell = clock
			(child as Compass).look_again(spot)
			return child
	var compass := Compass.new()
	compass.stone = one
	compass.spell = clock
	compass.needs = seeks
	one.add_child(compass)
	compass.look_again(spot)
	return compass


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	spell.join(self)
	spell.ended.connect(finish)
	_yaw = stone.yaw + PI * 0.8
	_speed = PUSH
	_needle = MeshInstance3D.new()
	_needle.mesh = _shape()
	_needle.material_override = _paint()
	_needle.scale = Vector3.ONE * 0.01
	add_child(_needle)
	var comes := create_tween()
	comes.tween_property(_needle, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.25)
	_follow()


## Says what it has found, and draws the line to it once more.
func look_again(spot: Acts.Spot) -> void:
	_look()
	if _to == Vector3.INF:
		spot.say("A compass", "It goes round and round. No hidden iron is near here.")
	else:
		spot.say("A compass", "It points to hidden iron, %d metres from here." % maxi(roundi(_flat(_to).length()), 1))
		_draw_line()


func _flat(to: Vector3) -> Vector3:
	return Vector3(to.x - global_position.x, 0.0, to.z - global_position.z)


func _look() -> void:
	_since = 0.0
	var magnet := MagnetStone.on(stone.mound)
	var found := Hidden.nearest(global_position, needs, func(thing: Thing) -> bool: return magnet != null and magnet.has_hold(thing))
	_to = found.at if found else Vector3.INF


func _physics_process(delta: float) -> void:
	if Matter.current.paused or _going:
		return
	_since += delta
	if _since > LOOKS_EVERY:
		var before := _to
		_look()
		if _to != Vector3.INF and (before == Vector3.INF or before.distance_to(_to) > ELSEWHERE):
			_draw_line()
	if _to == Vector3.INF:
		_speed = move_toward(_speed, WANDERS, delta * 3.0)
	else:
		var way := _flat(_to)
		_speed += (angle_difference(_yaw, atan2(-way.x, -way.z)) * STIFF - _speed * LOSES) * delta
	_yaw = wrapf(_yaw + _speed * delta, -PI, PI)
	stone.yaw = lerp_angle(stone.yaw, _yaw, 1.0 - exp(-FOLLOWS * delta))
	_follow()


## It hangs over the stone, and dips a little as it swings.
func _follow() -> void:
	if is_instance_valid(stone.mound):
		global_position = stone.mound.global_position + Vector3.UP * (stone.mound.tall + OVER)
	_needle.rotation = Vector3(0.02 * clampf(_speed, -4.0, 4.0), _yaw, 0.0)


func _draw_line() -> void:
	if _line:
		_line.finish()
		_line = null
	await get_tree().create_timer(LINE_AFTER, false).timeout
	if _going or _line or _to == Vector3.INF:
		return
	var way := _to - global_position
	_line = Flecks.between("points to", global_position + way.normalized() * LONG * 0.5, global_position + way.normalized() * minf(way.length(), LINE_LONG))
	var drawn := _line
	add_child(drawn)
	await get_tree().create_timer(LINE_STAYS, false).timeout
	if is_instance_valid(drawn):
		drawn.finish()
		if drawn == _line:
			_line = null


func finish() -> void:
	if _going:
		return
	_going = true
	if is_instance_valid(spell):
		spell.part(self)
	if is_instance_valid(_line):
		_line.finish()
	var goes := create_tween()
	goes.tween_property(_needle, "scale", Vector3.ONE * 0.01, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	goes.tween_callback(queue_free)


static func _paint() -> StandardMaterial3D:
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = load("res://magic/needle.png")
	skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	skin.roughness = 0.6
	skin.metallic_specular = 0.3
	# It is seen in the dark as well.
	skin.emission_enabled = true
	skin.emission_texture = skin.albedo_texture
	skin.emission_energy_multiplier = 0.35
	return skin


## A long thin lozenge with a ridge along it, above and below. The red end is at -Z.
static func _shape() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var ends: Array[Vector3] = [Vector3(0, 0, -LONG / 2.0), Vector3(WIDE / 2.0, 0, 0), Vector3(0, 0, LONG / 2.0), Vector3(-WIDE / 2.0, 0, 0)]
	for side: float in [1.0, -1.0]:
		var ridge := Vector3(0, RIDGE * side, 0)
		for n in 4:
			var one := ends[n]
			var other := ends[(n + 1) % 4]
			# Seen from outside, the corners go round clockwise.
			for corner: Vector3 in ([ridge, one, other] if side > 0.0 else [ridge, other, one]):
				tool.set_uv(Vector2(0.5 - corner.z / LONG * 0.98, 0.45 + corner.x / WIDE * 0.88))
				tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()
