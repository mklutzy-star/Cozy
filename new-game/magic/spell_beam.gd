class_name SpellBeam
extends Node3D
## The beam that a ball sends out with Laser. It starts at its origin and runs along -z for
## `length`, which can change every frame. What is solid makes a row of flattened balls
## that can be walked on, and everything else runs along it: flames, water, leaves, light.
## It is only the look.

## What stands in a row is made for this many metres, and then only as much shows as fits.
const MOST := 22.0

var ball: Ball
var wide := 0.2
var length := 1.0:
	set(value):
		length = clampf(value, 0.05, _most)
		_reach()

## Along y in here, which points to -z.
var _line := Node3D.new()
var _end := Node3D.new()
var _bar: FieldSkin
var _stretched: Array[Node3D] = []
## Rows of things, and how many of each there are to a metre.
var _rows: Dictionary[MultiMesh, float] = {}
var _dice := RandomNumberGenerator.new()
## How long it can get. The trail of a zap is many short ones.
var _most := MOST
## A ball of the same that is never shown, for the materials that both use.
var _look: SpellLook
var _leaving := false


func _init(what: Ball, its_wide := 0.2, most := MOST) -> void:
	ball = what
	wide = its_wide
	_most = most
	# It is where its ball is now, not where that was at the last tick.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	_look = SpellLook.new(ball, wide)
	_dice.seed = hash(ball.key())
	_line.rotation.x = -PI / 2.0
	add_child(_line)
	_line.add_child(_end)
	var solid := ball.is_solid()
	if solid and (ball.has("earth") or ball.has("nature") or ball.can("chill")):
		_stones()
	var out := 0.62 if solid else 0.5
	for element in Ball.ELEMENTS:
		if not ball.has(element):
			continue
		match element:
			"fire":
				if ball.has("water"):
					continue
				_tube(element, wide * out * 0.8, 9.0, 0.0)
				_flames()
			"water":
				if solid:
					continue
				_tube(element, wide * out, 7.0, 0.0)
			"wind":
				if ball.can("chill"):
					continue
				_tube(element, wide * (out + 0.25), 11.0, 0.72)
			"nature":
				if not ball.has("earth"):
					_tube(element, wide * 0.16, 0.0, 0.0)
				_leaves()
			"light":
				_ray()
			"dark":
				_tube(element, wide * (out + (0.12 if ball.kinds() > 1 else 0.0)), 5.0, 0.5 if ball.kinds() > 1 else 0.0)
			"space":
				if solid:
					_slab()
				else:
					_tube(element, wide * (out + 0.36), 1.0, 0.0, 1.0)
		out += 0.06
	if not solid:
		var splash := _show(SpellLook.card(), _crown())
		splash.reparent(_end, false)
		splash.scale = Vector3.ONE * wide * 7.0
	_look.free()
	_reach()


## It goes out in this many seconds and frees itself, even if its parent is freed first.
func leave(seconds := 0.25) -> void:
	if _leaving:
		return
	_leaving = true
	if not is_inside_tree():
		queue_free()
		return
	if get_parent() != get_tree().current_scene:
		reparent(get_tree().current_scene if get_tree().current_scene else get_tree().root)
	var fade := create_tween()
	fade.tween_property(_line, "scale", Vector3(0.01, 1, 0.01), seconds)
	fade.tween_callback(queue_free)


func _reach() -> void:
	for part in _stretched:
		part.scale.y = length
	for row: MultiMesh in _rows:
		row.visible_instance_count = clampi(ceili(length * _rows[row]), 1, row.instance_count)
	_end.position.y = length
	if _bar:
		_bar.paint.set_shader_parameter("until", length - _most / 2.0)


## A bar of force: a flat field whose lines run along it, with its top where they walk.
func _slab() -> void:
	const THICK := 0.13
	_bar = FieldSkin.new(Vector3(wide / 2.0 + 0.03, _most / 2.0, THICK), THICK * 0.9, ball)
	_bar.position = Vector3(0, _most / 2.0, 0.01 - THICK)
	_bar.paint.set_shader_parameter("grown", 1.0)
	_line.add_child(_bar)


## Flattened balls, one against the other, near enough level to walk on.
func _stones() -> void:
	var step := clampf(wide * 0.62, 0.12, 0.7)
	var places: Array[Transform3D] = []
	for n in ceili(_most / step):
		var turned := Basis(Vector3.UP, _dice.randi() % 4 * PI / 2.0) * Basis(Vector3.RIGHT, _dice.randf_range(-0.06, 0.06))
		var half := Vector3(wide * _dice.randf_range(0.54, 0.62), step * 0.95, wide * 0.24)
		places.append(Transform3D(Basis.from_scale(half) * turned, Vector3(_dice.randf_range(-0.04, 0.04) * wide, (n + 0.4) * step, -wide * 0.2)))
	_row(SpellLook.ball_mesh(), places, _look.skin_of_ball(), 1.0 / step, true)


func _flames() -> void:
	var tall := maxf(wide * 2.8, 0.4)
	var many := 1.0 / (tall * 0.24)
	var places: Array[Transform3D] = []
	for n in ceili(_most * many):
		var a := n * 2.4
		places.append(Transform3D(Basis.from_scale(Vector3(0.44, 1, 0.44) * tall * _dice.randf_range(0.8, 1.2)), Vector3(cos(a) * wide * 0.25, maxf(n / many - tall * 0.5, 0.0), sin(a) * wide * 0.25)))
	_row(SpellLook.tongue(), places, _look.skin_of_flames(), many)


func _leaves() -> void:
	var places: Array[Transform3D] = []
	var which: Array[int] = []
	var many := 13.0
	for n in ceili(_most * many):
		var a := n * 2.4
		var out := Vector3(cos(a), 0.5, sin(a)).normalized()
		if ball.has("earth"):
			# Only on top, where it doesn't trip anybody.
			out = Vector3(cos(a) * 0.7, 0.2, 1.0).normalized()
		var flower := _dice.randf() < 0.22
		var cell: int = SpellLook.FLOWERS[n % 4] if flower else SpellLook.LEAVES[n % 3]
		var tall := _dice.randf_range(0.24, 0.38) * clampf(wide / 0.3, 0.7, 1.15)
		places.append(Transform3D((SpellLook.pointing(out) * Basis(Vector3.UP, _dice.randf() * TAU)).scaled_local(Vector3(tall * (0.5 if cell < Growth.TALL_CELLS else 1.0), tall, tall * (0.5 if cell < Growth.TALL_CELLS else 1.0))), Vector3(out.x * wide * 0.3, (n + 0.5) / many, out.z * wide * (0.1 if ball.has("earth") else 0.3))))
		which.append(cell)
	_row(SpellLook.leaf(), places, _look.skin_of_plants(), many, false, which)


## A straight white ray, with a star at each end.
func _ray() -> void:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/look/ray.gdshader")
	skin.set_shader_parameter("along", 12.0)
	skin.set_shader_parameter("head", 0.004)
	skin.set_shader_parameter("tail", 0.01)
	var one: Array[Transform3D] = [Transform3D(Basis.from_scale(Vector3(wide * 3.0, 1, wide * 3.0)), Vector3.ZERO)]
	var ray := _row(SpellLook.tongue(), one, skin, 0.0)
	_stretched.append(ray)


func _tube(element: String, radius: float, speed: float, torn: float, lines := 0.0) -> void:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/look/beam.gdshader")
	var tones: Array = SpellLook.TONES[element].duplicate()
	if element == "nature":
		tones = [tones[2], tones[2], tones[3], tones[3]]
	elif element == "water" and ball.has("fire"):
		tones = [Color(1, 1, 1), Color(0.93, 0.95, 0.97), Color(0.80, 0.86, 0.91), Color(1.0, 0.76, 0.46)]
	skin.set_shader_parameter("tones", SpellLook.as_tones(tones))
	skin.set_shader_parameter("speed", speed)
	skin.set_shader_parameter("torn", torn)
	skin.set_shader_parameter("lines", lines)
	skin.set_shader_parameter("round_it", clampf(roundf(radius * 40.0), 5.0, 18.0))
	var tube := _show(_tube_mesh(), skin)
	tube.scale = Vector3(radius, 1, radius)
	_stretched.append(tube)


## What it does to the thing it hits: a flare in its own colours.
func _crown() -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/look/crown.gdshader")
	skin.set_shader_parameter("edge", 0.3)
	var tones := SpellLook.tones(ball)
	if ball.has("light"):
		skin.set_shader_parameter("rays", 1.0)
		skin.set_shader_parameter("glow", 1.0)
		skin.set_shader_parameter("halo", Vector3(1.0, 0.90, 0.60))
		skin.set_shader_parameter("edge", 0.5)
	else:
		skin.set_shader_parameter("flames", 0.7)
		skin.set_shader_parameter("tones", SpellLook.as_tones(tones.slice(0, 3)))
	return skin


func _show(mesh: Mesh, skin: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.add_child(part)
	return part


func _row(mesh: Mesh, places: Array[Transform3D], skin: Material, to_a_metre: float, shadow := false, which: Array[int] = []) -> MultiMeshInstance3D:
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.use_custom_data = true
	row.mesh = mesh
	row.instance_count = places.size()
	for n in places.size():
		row.set_instance_transform(n, places[n])
		row.set_instance_custom_data(n, Color(_dice.randf(), 0.0, which[n] if which else 0, 0.0))
	var part := MultiMeshInstance3D.new()
	part.multimesh = row
	part.material_override = skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.add_child(part)
	if to_a_metre > 0.0:
		_rows[row] = to_a_metre
	return part


## One metre of tube, one across from the middle to its skin.
static func _tube_mesh() -> Mesh:
	return SpellLook.shared("tube", func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		const SIDES := 10
		const CUTS := 24
		for n in CUTS + 1:
			for k in SIDES + 1:
				var a := TAU * k / SIDES
				tool.set_normal(Vector3(cos(a), 0, sin(a)))
				tool.set_uv(Vector2(float(n) / CUTS, float(k) / SIDES))
				tool.add_vertex(Vector3(cos(a), float(n) / CUTS, sin(a)))
		for n in CUTS:
			for k in SIDES:
				var i := n * (SIDES + 1) + k
				for corner: int in [i, i + 1, i + SIDES + 1, i + 1, i + SIDES + 2, i + SIDES + 1]:
					tool.add_index(corner)
		return tool.commit())
