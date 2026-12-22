class_name ItemIcons
extends Node
## Takes a small picture of each item's model, once, for the slots.

const SIDE := 128

static var current: ItemIcons

var _made: Dictionary[String, Texture2D] = {}


func _enter_tree() -> void:
	current = self


func icon(thing: Thing) -> Texture2D:
	if thing.picture:
		return thing.picture
	var model: String = "pot_bloom" if thing.bloomed else thing.facts.get("model", thing.id)
	if thing.id == "spell_sheet":
		model = "paper"
	if not _made.has(model):
		_made[model] = _picture(model, thing.facts.get("paint"))
	return _made[model]


func _picture(model: String, paint: Texture2D) -> Texture2D:
	var room := SubViewport.new()
	room.size = Vector2i(SIDE, SIDE)
	room.own_world_3d = true
	room.transparent_bg = true
	room.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(room)
	var part := MeshInstance3D.new()
	part.mesh = ItemModels.mesh(model)
	part.material_override = ItemModels.material(paint)
	part.rotation = Vector3(0, 0.5, 0)
	if model == "quill" or model == "besom":
		part.rotation = Vector3(0, 0, -0.6)
	elif model == "book":
		part.rotation = Vector3(0.95, 0.45, 0)
	room.add_child(part)
	var bounds := part.transform * part.mesh.get_aabb()
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(bounds.size.y, bounds.size.x) * 1.12
	camera.near = 0.01
	room.add_child(camera)
	camera.look_at_from_position(bounds.get_center() + Vector3(0, 0.8, 2.0), bounds.get_center())
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.7, 0)
	sun.light_energy = 1.6
	room.add_child(sun)
	var fill := Environment.new()
	fill.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	fill.ambient_light_color = Color.WHITE
	fill.ambient_light_energy = 0.7 if paint else 1.5
	camera.environment = fill
	return room.get_texture()
