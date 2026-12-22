class_name Sprig
extends Node3D
## Leaves and small flowers that grow where Quicken lands.

const GREENS: Array[Color] = [Color("5f8f45"), Color("86b05a")]
const PETAL := Color("e8a0a8")


## Leaves in a round patch, standing up from the ground or a wall.
static func patch(wide: float, tall: float, normal: Vector3) -> Sprig:
	var roots: Array[Transform3D] = []
	for n in 26:
		var out := Vector2.from_angle(randf() * TAU) * wide * sqrt(randf())
		roots.append(Transform3D(_lean().scaled(Vector3.ONE * tall * randf_range(0.6, 1.1)), Vector3(out.x, 0, out.y)))
	var sprig := Sprig.new()
	sprig._build(roots, tall)
	sprig.basis = Shapes.upright_on(normal)
	return sprig


## Leaves that break out all over a thing.
static func over(mesh: Mesh, tall: float) -> Sprig:
	var faces := mesh.get_faces()
	var roots: Array[Transform3D] = []
	for n in 22:
		var k := (randi() % (faces.size() / 3)) * 3
		var at := (faces[k] + faces[k + 1] + faces[k + 2]) / 3.0
		roots.append(Transform3D(_lean().scaled(Vector3.ONE * tall * randf_range(0.6, 1.2)), at))
	var sprig := Sprig.new()
	sprig._build(roots, tall)
	return sprig


static func _lean() -> Basis:
	return Basis.from_euler(Vector3(randf_range(-0.6, 0.6), randf() * TAU, 0))


func _build(roots: Array[Transform3D], tall: float) -> void:
	for tone in 2:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for n in range(tone, roots.size(), 2):
			tool.append_from(Shapes.leaf(), 0, roots[n])
		_add(tool, GREENS[tone])
	var petals := SurfaceTool.new()
	petals.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in range(0, roots.size(), 5):
		var top := roots[n] * Vector3(0, 1.0, 0)
		petals.append_from(Shapes.disc(), 0, Transform3D(Basis.from_euler(Vector3(0.5, n, 0)).scaled(Vector3.ONE * tall * 0.16), top))
	_add(petals, PETAL)


func _add(tool: SurfaceTool, color: Color) -> void:
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.material_override = Shapes.flat(color, 1.0, true)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)


func grow() -> void:
	var full := scale
	scale = full * 0.02
	create_tween().tween_property(self, "scale", full, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
