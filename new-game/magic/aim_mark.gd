class_name AimMark
extends Node3D
## Shows on the ground where a spell will land, or lights up the gap it will shut.

var _ring := MeshInstance3D.new()
var _pane := MeshInstance3D.new()
var _skin := Shapes.flat(Color.WHITE, 0.5)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	for n in 33:
		var out := Vector3(cos(TAU * n / 32.0), 0, sin(TAU * n / 32.0))
		inner.append(out * 0.96)
		outer.append(out)
	Shapes.strip(inner, outer, tool)
	_ring.mesh = tool.commit()
	_pane.mesh = QuadMesh.new()
	for part in [_ring, _pane]:
		part.material_override = _skin
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visible = false
		add_child(part)


func show_for(target: Dictionary, color: Color) -> void:
	_ring.visible = target.has("wide")
	_pane.visible = target.has("pane")
	_skin.albedo_color = Color(color, 0.5)
	if _ring.visible:
		_ring.global_transform = Transform3D(Shapes.upright_on(target.normal).scaled_local(Vector3(target.wide, 1, target.wide)), target.at + target.normal * 0.04)
	if _pane.visible:
		var gap: Dictionary = target.pane
		_pane.global_transform = Transform3D(gap.turn, gap.at + Vector3.UP * gap.tall / 2.0)
		(_pane.mesh as QuadMesh).size = Vector2(gap.wide, gap.tall)


func clear() -> void:
	_ring.visible = false
	_pane.visible = false
