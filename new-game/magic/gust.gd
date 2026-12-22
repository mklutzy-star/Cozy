class_name Gust
extends Node3D
## A gust of wind, for about a second. Thrown, it runs on over the ground. Anywhere else it
## goes outwards, all round.

const LASTS := 0.9
## In metres a second. A slower wind fans a fire. From here on it blows a small one out,
## and drives a big one along.
const HARD := 10.0
## How far to either side of its line it is felt.
const WIDE := 0.9
const COLOR := Color("fbf6e6")

## Metres a second.
var speed := 8.0
## Where it runs to. Zero for all round.
var way := Vector3.ZERO
## How far it goes. 0 for as far as its speed takes it.
var far := 0.0

var _reach := 3.0
var _age := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var matter := Matter.current
	_reach = far if far > 0.0 else 1.5 + speed * (0.42 if way else 0.25)
	if way:
		var wall := matter.ray(global_position + Vector3.UP * 0.2, global_position + Vector3.UP * 0.2 + way * _reach, Matter.GROUND | Matter.BARRIER)
		if wall:
			_reach = maxf(global_position.distance_to(wall.position), 0.5)
	matter.blown.emit(global_position + way * _reach * 0.5, _reach * (0.6 if way else 1.0), (way if way else Vector3.UP) * speed)
	for blaze: Blaze in matter.blazes.duplicate():
		var there := blaze.global_position
		var out := there - global_position
		if way:
			out = there - Geometry3D.get_closest_point_to_segment(there, global_position, global_position + way * _reach)
		if not blaze.is_burning() or out.length() > (WIDE + 0.4 if way else _reach):
			continue
		if speed < HARD:
			blaze.fan()
		else:
			blaze.gust(way if way else Vector3(out.x, 0, out.z).normalized())
	if way:
		_show_along()
	else:
		_show_round()


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	if _age > LASTS:
		queue_free()
		return
	var now := speed * sqrt(1.0 - _age / LASTS)
	if way:
		Matter.current.blow_along(global_position, global_position + way * _reach, WIDE, now)
	else:
		Matter.current.blow_out(global_position, _reach, now)


## A cone of torn air that lies on its side, with lines in it.
func _show_along() -> void:
	var cone := Whirl.new("air")
	cone.tall = _reach
	cone.wide = minf(0.5 + speed * 0.05, 1.3)
	cone.torn = 0.8
	cone.flecks = 34
	cone.transform = Transform3D(Shapes.upright_on(way), global_position + Vector3.UP * 0.35)
	get_parent().add_child(cone)
	cone.pass_by(0.3)
	streaks(global_position, way, _reach, get_parent())


## Rings of torn air that run out from the middle, low over the ground.
func _show_round() -> void:
	get_parent().add_child(Shapes.dust_ring(global_position + Vector3.UP * 0.1, Color("dcd9c6"), _reach * 0.7, 20))
	for n in 3:
		var hoop := MeshInstance3D.new()
		hoop.mesh = SpellLook.hoop_mesh()
		hoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hoop.material_override = SpellLook.shared("gust round", _torn_air)
		hoop.rotation.y = n * 2.1
		add_child(hoop)
		var rim: float = _reach * [1.0, 0.74, 0.5][n]
		var high: float = [0.5, 0.75, 1.0][n]
		var run := hoop.create_tween()
		run.tween_method(func(t: float) -> void:
			var out := lerpf(0.15, rim, 1.0 - (1.0 - t) * (1.0 - t))
			hoop.scale = Vector3(out, high * minf(minf(t * 5.0, (1.0 - t) * 2.5), 1.0) + 0.01, out), 0.0, 1.0, LASTS - 0.05)


static func _torn_air() -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = load("res://magic/look/gust.gdshader")
	made.set_shader_parameter("cells", Vector2(9, 3))
	made.set_shader_parameter("pixels", Vector2(150, 9))
	made.set_shader_parameter("speed", 0.5)
	made.set_shader_parameter("torn", 0.62)
	return made


## The two edges of a line that winds in to the middle, from this far out.
static func curl(start: float, wide: float, high: float) -> Array[PackedVector3Array]:
	var lefts := PackedVector3Array()
	var rights := PackedVector3Array()
	for n in 41:
		var t := n / 40.0
		var out := Vector3(cos(start + t * 5.0), 0, sin(start + t * 5.0)) * wide * (1.0 - t * 0.93)
		var up := high + 0.25 * t * t + 0.05 * sin(t * 9.0)
		var half := 0.045 * sin(PI * clampf(t * 0.95 + 0.03, 0.0, 1.0))
		lefts.append(out + Vector3.UP * (up - half))
		rights.append(out + Vector3.UP * (up + half))
	return [lefts, rights]


## Lines of wind side by side, that run straight ahead.
static func streaks(from: Vector3, ahead: Vector3, reach: float, world: Node) -> void:
	for n in 5:
		var side := ahead.cross(Vector3.UP) * (n - 2) * 0.35 + Vector3.UP * (0.3 + 0.28 * ((n * 2) % 5))
		var lefts := PackedVector3Array()
		var rights := PackedVector3Array()
		for k in 21:
			var t := k / 20.0
			var at := side * (1.0 + t) + ahead * reach * t + Vector3.UP * 0.08 * sin(t * 9.0 + n)
			var half := 0.045 * sin(PI * t)
			lefts.append(at - Vector3.UP * half)
			rights.append(at + Vector3.UP * half)
		var band := Shapes.ribbon(lefts, rights, COLOR)
		world.add_child(band)
		band.global_position = from
		Shapes.draw_along(band, 0.7, n * 0.06)
