class_name DoorSkin
extends Node3D
## What a hole in space looks like: stars inside a rim of lines of force, with a wreath of
## whatever else is in the spell. One from a single ball turns towards whoever looks at it, so
## that it is round from every side. One from a wall of balls lies in that wall.

## How far its lines reach over its edge, in metres.
const LIP := 0.09
const CUTS := 56
## Big pixels in a metre.
const FINE := 44.0
## How far open it is while there is nowhere to go.
const SHUT := 0.2
## How much of it goes when it is between the camera and the detective.
const THINS := 0.88

var paint := ShaderMaterial.new()

var _half := Vector2.ONE
var _bend := 1.0
var _turns := true
var _player: Player
var _face := Node3D.new()
var _wreath := Node3D.new()
var _thin := 0.0
var _stretch := 1.0
var _give: Tween
var _dice := RandomNumberGenerator.new()


func _init(half := Vector2.ONE, bend := 1.0, what: Ball = null, player: Player = null, turns := true) -> void:
	_half = half
	_bend = bend
	_turns = turns
	_player = player
	paint.shader = load("res://magic/look/door.gdshader")
	paint.set_shader_parameter("sides", half)
	paint.set_shader_parameter("bend", bend)
	paint.set_shader_parameter("lip", minf(LIP, bend * 0.3))
	paint.set_shader_parameter("fine", maxf(FINE, 16.0 / bend))
	paint.set_shader_parameter("grown", 0.0)
	_face.top_level = true
	_face.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_face)
	var sheet := QuadMesh.new()
	sheet.size = (half + Vector2.ONE * LIP * 1.7) * 2.0
	_show(sheet, paint)
	if what == null:
		return
	paint.set_shader_parameter("secret", 1.0 if what.can("secret") else 0.0)
	_wreath.scale = Vector3.ONE * 0.01
	_face.add_child(_wreath)
	_dress(what)


func _show(mesh: Mesh, skin: Material, on := _face) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	_add(part, skin, on)
	return part


func _add(part: GeometryInstance3D, skin: Material, on: Node3D) -> void:
	part.material_override = skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# What is seen through a door has no doors in it.
	part.layers = DoorView.UNSEEN
	on.add_child(part)


func _process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	var here := (get_parent() as Node3D).get_global_transform_interpolated()
	var size := here.basis.get_scale().x * _stretch
	var out := eye.global_position - here.origin
	if _turns and out.length() > 0.02:
		here.basis = Basis.looking_at(-out, eye.global_basis.y).scaled(Vector3.ONE * size)
	else:
		here.basis = here.basis.orthonormalized().scaled(Vector3.ONE * size)
	_face.global_transform = here
	var hides := false
	if _player and not _player.passing:
		var chest := _player.global_position + Vector3.UP * 1.1
		var near := Geometry3D.get_closest_point_to_segment(here.origin, eye.global_position, chest)
		hides = near.distance_to(here.origin) < maxf(_half.x, _half.y) * size and (chest - here.origin).dot(out) < 0.0
	_thin = move_toward(_thin, THINS if hides else 0.0, delta * 5.0)
	paint.set_shader_parameter("thin", _thin)
	_wreath.visible = _thin < 0.3


## A slit while it leads nowhere, and wide open once it leads somewhere.
func open(wide: float, seconds := 0.5) -> void:
	var grow := create_tween().set_parallel().set_trans(Tween.TRANS_BACK if wide > 0.5 else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	grow.tween_property(paint, "shader_parameter/grown", wide, seconds)
	grow.tween_property(_wreath, "scale", Vector3.ONE * maxf(wide, 0.01), seconds)


func close(seconds := 0.3) -> void:
	open(0.0, seconds)


## It gives way for something that is bigger than it is, and springs back.
func stretch(wide: float) -> void:
	if wide <= 1.01:
		return
	if _give:
		_give.kill()
	_give = create_tween()
	_give.tween_property(self, "_stretch", wide * 1.1, 0.07)
	_give.tween_property(self, "_stretch", 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Something goes through it here.
func ring(at: Vector3) -> void:
	var spot := _face.global_transform.affine_inverse() * at
	create_tween().tween_method(func(age: float) -> void: paint.set_shader_parameter("ripple", Vector3(spot.x, spot.y, age)), 0.0, 1.0, 0.7)


# --- What grows round it ---------------------------------------------------------------------

func _dress(what: Ball) -> void:
	_dice.seed = hash(what.key())
	# Never shown. It is here for the materials that balls of the same have.
	var look := SpellLook.new(what)
	var size := clampf(minf(_half.x, _half.y), 0.08, 1.2)
	if what.has("wind"):
		_show(_band(0.02, 0.36 * size), _torn_air(what), _wreath)
	if what.has("dark") and not what.can("black_fire"):
		_flames(_night(), size * 0.5, 0.0)
	if what.has("light"):
		_rays(size)
	if what.has("water") and not what.can("chill"):
		_show(_hose(0.075 * size), _running(what), _wreath)
	if what.has("earth") or what.can("chill"):
		_stones(look.skin_of_ball(), size)
	if what.has("nature"):
		_leaves(what, look.skin_of_plants(), size)
	if what.has("fire") and not what.has("water"):
		_flames(look.skin_of_flames(), size * 0.46, 0.7)
	look.free()


## Many of one piece all round it, this many metres from each other. `place` gives each its
## basis, how far over the edge it stands, and which picture it has.
func _ring_of(mesh: Mesh, skin: Material, apart: float, place: Callable) -> void:
	var around := _around()
	var many := maxi(roundi(around / apart), 6)
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.use_custom_data = true
	row.mesh = mesh
	row.instance_count = many
	for n in many:
		var edge := _edge(around * n / many)
		var piece: Array = place.call(n, Vector3(edge[1].x, edge[1].y, 0))
		var at := edge[0] + edge[1] * (piece[1] as float)
		row.set_instance_transform(n, Transform3D(piece[0] as Basis, Vector3(at.x, at.y, 0)))
		row.set_instance_custom_data(n, Color(_dice.randf(), float(n) / many, piece[2] as float, 0))
	var part := MultiMeshInstance3D.new()
	part.multimesh = row
	_add(part, skin, _wreath)


## Tongues that lean upwards as much as `rises` says.
func _flames(skin: Material, tall: float, rises: float) -> void:
	_ring_of(SpellLook.tongue(), skin, tall * 0.3, func(_n: int, out: Vector3) -> Array:
		var way := (out + Vector3.UP * rises).normalized()
		var high := tall * _dice.randf_range(0.7, 1.25)
		return [SpellLook.pointing(way).scaled_local(Vector3(high * 0.62, high, high * 0.62)), -0.12 * tall, 0])


## An arch of stones, one against the other.
func _stones(skin: Material, size: float) -> void:
	_ring_of(SpellLook.ball_mesh(), skin, 0.2 * size, func(n: int, out: Vector3) -> Array:
		var lies := SpellLook.pointing(out) * Basis(Vector3.UP, (n % 4) * PI / 2.0)
		var half := Vector3(0.13, 0.12 + 0.05 * (n % 2), 0.13) * size * _dice.randf_range(0.92, 1.12)
		return [lies * Basis(Vector3.UP, _dice.randf_range(-0.2, 0.2)).scaled_local(half), 0.07 * size, 0])


func _leaves(what: Ball, skin: Material, size: float) -> void:
	var flowers := SpellLook.NIGHT_FLOWERS if what.can("night_flowers") else SpellLook.FLOWERS
	_ring_of(SpellLook.leaf(), skin, 0.085 * size, func(n: int, out: Vector3) -> Array:
		var flower := n % 3 == 0
		@warning_ignore("integer_division")
		var cell: int = flowers[n / 3 % flowers.size()] if flower else SpellLook.LEAVES[n % SpellLook.LEAVES.size()]
		var tall := size * (0.36 if flower else 0.29) * _dice.randf_range(0.8, 1.2)
		var wide := tall * (0.5 if cell < Growth.TALL_CELLS else 1.0)
		var way := (out + Vector3(0, 0.25, _dice.randf_range(-0.6, 0.6))).normalized()
		return [(SpellLook.pointing(way) * Basis(Vector3.UP, _dice.randf() * TAU)).scaled_local(Vector3(wide, tall, wide)), 0.02, cell])


## Long and short ones in turn, that go round it slowly.
func _rays(size: float) -> void:
	for turn_of: float in [1.0, -1.0]:
		var skin: Material = SpellLook.shared("door ray %s" % turn_of, func() -> Material: return Shapes.flat(Color(1.0, 0.99, 0.90) if turn_of > 0.0 else Color(1.0, 0.86, 0.45)))
		_ring_of(SpellLook.shared("spike", _spike), skin, 0.42 * size, func(n: int, out: Vector3) -> Array:
			var tall := size * (0.62 if n % 2 == 0 else 0.34) * (1.0 if turn_of > 0.0 else 0.8)
			return [SpellLook.pointing(out).scaled_local(Vector3(0.09 * size, tall, 1.0)), 0.0, 0])
		if _turns:
			var row := _wreath.get_child(-1) as Node3D
			row.create_tween().set_loops().tween_property(row, "rotation:z", TAU * turn_of, 40.0).as_relative()


func _torn_air(what: Ball) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/look/gust.gdshader")
	var dust := what.can("dust")
	skin.set_shader_parameter("pale", Vector3(0.98, 0.90, 0.70) if dust else Vector3(1.0, 1.0, 0.98))
	skin.set_shader_parameter("tone", Vector3(0.88, 0.76, 0.52) if dust else Vector3(0.88, 0.91, 0.89))
	skin.set_shader_parameter("dark", Vector3(0.70, 0.56, 0.38) if dust else Vector3(0.68, 0.74, 0.76))
	skin.set_shader_parameter("cells", Vector2(maxf(roundf(_around() * 1.4), 4.0), 3.0))
	skin.set_shader_parameter("pixels", Vector2(roundf(_around() * 26.0), 11.0))
	skin.set_shader_parameter("speed", 1.6 / _around())
	skin.set_shader_parameter("torn", 0.3)
	return skin


func _running(what: Ball) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/look/beam.gdshader")
	skin.set_shader_parameter("tones", SpellLook.as_tones([Color(1, 1, 1), Color(0.93, 0.95, 0.97), Color(0.80, 0.86, 0.91), Color(1.0, 0.76, 0.46)] if what.has("fire") else SpellLook.TONES.water))
	skin.set_shader_parameter("speed", 2.4)
	skin.set_shader_parameter("round_it", 5.0)
	skin.set_shader_parameter("is_ring", 1.0)
	return skin


func _night() -> ShaderMaterial:
	return SpellLook.shared("door night", func() -> ShaderMaterial:
		var skin := ShaderMaterial.new()
		skin.shader = load("res://magic/look/flames.gdshader")
		var shades: Array = SpellLook.SHADES
		skin.set_shader_parameter("tones", SpellLook.as_tones([shades[0], shades[0], shades[1], shades[2]]))
		skin.set_shader_parameter("fast", 0.45)
		skin.set_shader_parameter("pixels", Vector2(9, 13))
		return skin)


## How long its edge is.
func _around() -> float:
	return 4.0 * (_half.x + _half.y - 2.0 * _bend) + TAU * _bend


## A place on its edge, this far along that, and which way is out there.
func _edge(along: float) -> Array[Vector2]:
	var core := _half - Vector2.ONE * _bend
	var straight: Array[float] = [core.y * 2.0, core.x * 2.0, core.y * 2.0, core.x * 2.0]
	var corners: Array[Vector2] = [Vector2(core.x, -core.y), core, Vector2(-core.x, core.y), -core]
	for side in 4:
		var out := Vector2.RIGHT.rotated(side * PI / 2.0)
		if along <= straight[side]:
			return [corners[side] + out * _bend - out.orthogonal() * along, out]
		along -= straight[side]
		if along <= _bend * PI / 2.0:
			out = out.rotated(along / _bend)
			return [corners[(side + 1) % 4] + out * _bend, out]
		along -= _bend * PI / 2.0
	return [corners[0] + Vector2.RIGHT * _bend, Vector2.RIGHT]


## A flat strip that runs round its edge, from this far over that to this much further.
func _band(from: float, tall: float) -> ArrayMesh:
	return _swept(CUTS, 1, func(out: Vector2, up: int) -> Array: return [Vector3(out.x, out.y, 0) * (from + tall * up), Vector3.BACK], 1.0)


## A round hose along its edge, this far from the middle of it to its skin.
func _hose(thick: float) -> ArrayMesh:
	return _swept(CUTS, 6, func(out: Vector2, up: int) -> Array:
		var way := Vector3(out.x, out.y, 0) * cos(TAU * up / 6.0) + Vector3.BACK * sin(TAU * up / 6.0)
		return [way * thick, way], _around())


## A strip along its edge that is `ups` cells across. UV.x runs along it up to `long`, and
## UV.y across it.
func _swept(cuts: int, ups: int, place: Callable, long: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in cuts + 1:
		var edge := _edge(_around() * k / cuts)
		for up in ups + 1:
			var piece: Array = place.call(edge[1], up)
			tool.set_normal(piece[1] as Vector3)
			tool.set_uv(Vector2(long * k / cuts, float(up) / ups))
			tool.add_vertex(Vector3(edge[0].x, edge[0].y, 0) + (piece[0] as Vector3))
	for k in cuts:
		for up in ups:
			var i := k * (ups + 1) + up
			for corner: int in [i, i + 1, i + ups + 1, i + ups + 1, i + 1, i + ups + 2]:
				tool.add_index(corner)
	return tool.commit()


static func _spike() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.BACK)
	for corner: Vector3 in [Vector3(-0.5, 0, -0.004), Vector3(0, 1, -0.004), Vector3(0.5, 0, -0.004)]:
		tool.add_vertex(corner)
	return tool.commit()
