class_name FairyLights
extends Left
## Lights on every twig of a plant that sleeps under snow: gold, rose and blue. They go when
## it wakes.

## So many on a tree and on a bush.
const MANY := {"tree": 170, "bush": 70}
const LOOKS_EVERY := 0.4
const SHINES := Color("ffd9a0")
## As FleckRecipes has them: which colours, and the tones round the white heart.
const TONES := [["gold", 2, 4], ["petals", 2, 3], ["lit snow", 1, 3]]

static var _dot: QuadMesh

## The plant that they hang on.
var host: Node3D

var _skin := ShaderMaterial.new()
var _since := 0.0


## Every plant that sleeps this near to a place is alight. False if there is none.
static func hang(spot: Acts.Spot, near: float) -> bool:
	var plants: Array[Node3D] = []
	for shrub in Shrub.around(spot.at, near, true):
		plants.append(shrub)
	for growth in Growth.around(spot.at, near):
		if growth.asleep:
			plants.append(growth)
	for plant in plants:
		if plant.has_node("FairyLights"):
			continue
		var lights := FairyLights.new()
		lights.name = "FairyLights"
		lights.what = "fairy lights"
		lights.host = plant
		lights.caster = spot.caster
		plant.add_child(lights)
	return not plants.is_empty()


func tags() -> Array:
	return []


func holds(_at: Vector3) -> bool:
	return false


func most() -> int:
	return 16


func _begin() -> void:
	var places := _on_shrub(host as Shrub) if host is Shrub else (host as Growth).tips()
	if _dot == null:
		_dot = QuadMesh.new()
		_dot.size = Vector2.ONE
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _dot
	many.instance_count = places.size()
	var box := AABB(places[0] if places else Vector3.ZERO, Vector3.ZERO)
	for n in places.size():
		many.set_instance_transform(n, Transform3D(Basis.IDENTITY, places[n]))
		many.set_instance_custom_data(n, Color(n % TONES.size(), randf(), randf(), 0))
		box = box.expand(places[n])
	_skin.shader = load("res://magic/fairy_lights.gdshader")
	var tones := PackedVector3Array()
	for its: Array in TONES:
		for k: int in [1, 2]:
			var tone := Color((FleckRecipes.TONES[its[0]] as Array)[its[k]] as String)
			tones.append(Vector3(tone.r, tone.g, tone.b))
	_skin.set_shader_parameter("tones", tones)
	var part := MultiMeshInstance3D.new()
	part.multimesh = many
	part.material_override = _skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.top_level = true
	part.custom_aabb = box.grow(0.3)
	add_child(part)
	part.global_transform = Transform3D.IDENTITY
	# All of them at once.
	create_tween().tween_method(func(share: float) -> void: _skin.set_shader_parameter("lit", share), 0.0, 1.0, 0.25)
	var glow := Glow.new(SHINES, 0.4, 4.0)
	add_child(glow)
	glow.global_position = box.get_center()


## Places on the outside of a bush or in the crown of a tree.
func _on_shrub(shrub: Shrub) -> PackedVector3Array:
	var places := PackedVector3Array()
	var mesh := Shrub.mesh_of(shrub.kind)
	if mesh == null:
		return places
	var faces := mesh.get_faces()
	var lowest := mesh.get_aabb().size.y * (0.45 if shrub.kind == "tree" else 0.12)
	@warning_ignore("integer_division")
	var triangles := faces.size() / 3
	for n in (MANY[shrub.kind] as int) * 3:
		var k := (randi() % triangles) * 3
		var at := (faces[k] + faces[k + 1] + faces[k + 2]) / 3.0
		if at.y > lowest and places.size() < (MANY[shrub.kind] as int):
			places.append(shrub.global_transform * (at * shrub.size * 1.03))
	return places


func _process(delta: float) -> void:
	_since += delta
	if _since < LOOKS_EVERY:
		return
	_since = 0.0
	if not is_instance_valid(host) or not host.get("asleep"):
		finish()


func _end() -> void:
	var goes := create_tween()
	goes.tween_method(func(share: float) -> void: _skin.set_shader_parameter("lit", share), 1.0, 0.0, 0.6)
	goes.tween_callback(queue_free)
