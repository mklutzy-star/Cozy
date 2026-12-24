class_name InOne
extends RefCounted
## A part of a building is drawn once for each paint on it. Where the paint doesn't show, one
## mesh without any does for the whole part: for its shadow, and for rooms far away.

## Rooms seen from far off, through an open door or shop front, are this plain.
const FAR_ROOMS := Color(0.33, 0.29, 0.24)

static var _far_paint: StandardMaterial3D


## Lets one mesh cast the shadow of this part. A part with doors in it needs the paint that
## turns them.
static func cast_shadow(part: MeshInstance3D, turning: ShaderMaterial = null) -> void:
	var shade := _twin(part, "_shadow", [Mesh.ARRAY_TEX_UV2] if turning else [])
	shade.material_override = turning
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.visibility_range_end = part.visibility_range_end
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Shows these rooms plainly from where they are no longer drawn, up to this far away.
static func show_from_afar(rooms: MeshInstance3D, up_to: float) -> void:
	if not _far_paint:
		_far_paint = StandardMaterial3D.new()
		_far_paint.albedo_color = FAR_ROOMS
		_far_paint.roughness = 1.0
	var plain := _twin(rooms, "_from_afar", [Mesh.ARRAY_NORMAL])
	plain.material_override = _far_paint
	plain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plain.visibility_range_begin = rooms.visibility_range_end
	plain.visibility_range_end = up_to


## The same part as one mesh, with nothing but its corners and what else is asked for.
static func _twin(part: MeshInstance3D, ending: String, keeps: Array) -> MeshInstance3D:
	var join := SurfaceTool.new()
	for surface in part.mesh.get_surface_count():
		join.append_from(part.mesh, surface, Transform3D.IDENTITY)
	var whole := join.commit_to_arrays()
	var bare: Array = []
	bare.resize(Mesh.ARRAY_MAX)
	for what: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_INDEX] + keeps:
		bare[what] = whole[what]
	var twin := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bare)
	twin.name = part.name + ending
	twin.mesh = mesh
	twin.extra_cull_margin = part.extra_cull_margin
	part.add_child(twin)
	return twin
