class_name Swoosh
extends MeshInstance3D
## The streak that a blade leaves in the air. It joins the places where the blade was, and
## there are several of them in each frame, so that a fast blow stays round.

const SHADER := preload("swoosh.gdshader")
const LASTS := 0.17
## Its edge isn't smooth: here and there a pixel sticks out, as big as in the shader.
const PIXEL := 0.04
## How much of the blade leaves a streak, and how wide the one behind a thrust is.
const SHARE := 0.62
const NARROW := 0.05
const GOLD: Array[Color] = [Color("fffbe0"), Color("ffe9a0"), Color("f2bd55"), Color("b5762f")]
const STEEL: Array[Color] = [Color("ffffff"), Color("deedf7"), Color("a9c4db"), Color("708cad")]

## Each place: the tip, the other edge of the streak, how many seconds old it is, and how
## far the tip had come.
var _tips := PackedVector3Array()
var _edges := PackedVector3Array()
var _ages := PackedFloat32Array()
var _runs := PackedFloat32Array()
var _drawn := ImmediateMesh.new()
var _skin := ShaderMaterial.new()


func _init() -> void:
	mesh = _drawn
	_skin.shader = SHADER
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Begins a new streak, for a blade of this many metres. A charged one is golden.
func begin(blade: float, charged: bool) -> void:
	_tips.clear()
	_edges.clear()
	_ages.clear()
	_runs.clear()
	var tones := GOLD if charged else STEEL
	for n in 4:
		_skin.set_shader_parameter(["light", "pale", "middle", "dark"][n], tones[n])
	_skin.set_shader_parameter("wide", blade * SHARE)


func add(inner: Vector3, tip: Vector3, age := 0.0) -> void:
	_add(tip, tip.lerp(inner, SHARE), age)


## A thrust goes along the blade, so its streak lies on both sides of the line, towards
## whoever looks.
func add_thrust(tip: Vector3, eye: Vector3, age := 0.0) -> void:
	var way := tip - (_tips[-1] + _edges[-1]) / 2.0 if _tips else Vector3.ZERO
	var side := way.cross(eye - tip).normalized() * NARROW
	_add(tip + side, tip - side, age)


func _add(tip: Vector3, edge: Vector3, age: float) -> void:
	_runs.append(_runs[-1] + _tips[-1].distance_to(tip) if _runs else 0.0)
	_tips.append(tip)
	_edges.append(edge)
	_ages.append(age)


func _physics_process(delta: float) -> void:
	for n in _ages.size():
		_ages[n] += delta
	while _ages and _ages[0] > LASTS * 1.3:
		_tips.remove_at(0)
		_edges.remove_at(0)
		_ages.remove_at(0)
		_runs.remove_at(0)


## The weapon itself is drawn a little behind, somewhere between two frames of the physics,
## and the streak must not run ahead of it.
func _process(_delta: float) -> void:
	_drawn.clear_surfaces()
	var ahead := (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	var many := 0
	while many < _ages.size() and _ages[many] >= ahead:
		many += 1
	if many < 2:
		return
	_drawn.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _skin)
	for n in many:
		var wide := _tips[n].distance_to(_edges[n])
		var out := _edges[n].direction_to(_tips[n]) * PIXEL
		for side in 2:
			_drawn.surface_set_uv(Vector2((_ages[n] - ahead) / LASTS, wide))
			_drawn.surface_set_uv2(Vector2(_runs[n], wide + PIXEL if side else -PIXEL))
			_drawn.surface_add_vertex(_edges[n] - out if side else _tips[n] + out)
	_drawn.surface_end()
