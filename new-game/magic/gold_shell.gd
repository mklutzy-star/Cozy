class_name GoldShell
extends Left
## The shape of whoever or whatever the pollen stuck to, in gold frost. It grows over them
## from the ground up, and it stays as it is when they have gone: a person who has walked on
## still stands there. See docs/research/leftovers.md.

## Seconds until it is all there.
const COMES_IN := 1.1
## How far it stands off from what is in it, in metres.
const THICK := 0.014
const MOST_AT_ONCE := 5
## A person, for whoever walks into it.
const WAIST := 0.24
const GLINTS := 7

var _skin := ShaderMaterial.new()
var _shape: ArrayMesh
var _body := StaticBody3D.new()
## What is still in it, if it is a thing.
var _inside: Thing


## A shell for everything that pollen sticks to there, and for the detective if it sticks to
## them. False if there is nobody and nothing.
static func grow_round(spot: Acts.Spot) -> bool:
	var count := 0
	# The pollen is in the shell now, and not on it.
	spot.shown.append("gold")
	for thing in spot.things(spot.reach + 1.0):
		if count < MOST_AT_ONCE and Stuck.is_on(thing, "gold"):
			Stuck.off(thing, "gold")
			_grow(spot, thing.global_position, _of([thing.mesh], thing.global_position), thing)
			count += 1
	if spot.caster and Stuck.is_on(spot.caster, "gold") and spot.caster.global_position.distance_to(spot.at) < spot.reach + 1.0:
		Stuck.off(spot.caster, "gold")
		var parts: Array[MeshInstance3D] = []
		for part: MeshInstance3D in spot.caster.model.find_children("*", "MeshInstance3D", true, false):
			if part.is_visible_in_tree():
				parts.append(part)
		_grow(spot, spot.caster.model.global_position, _of(parts, spot.caster.model.global_position), null)
		count += 1
	return count > 0


static func _grow(spot: Acts.Spot, at: Vector3, its: ArrayMesh, thing: Thing) -> void:
	var shell := GoldShell.new()
	shell.what = "gold shell"
	shell.caster = spot.caster
	shell._shape = its
	shell._inside = thing
	shell.reach = maxf(its.get_aabb().size.x, its.get_aabb().size.z) * 0.5 + 0.1
	shell.high = its.get_aabb().end.y + 0.1
	shell.position = at
	spot.world.add_child(shell)


## One mesh of all these parts, just as they are held now, seen from a place.
static func _of(parts: Array, from: Vector3) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: MeshInstance3D in parts:
		var place := part.global_transform
		place.origin -= from
		for surface in part.mesh.get_surface_count():
			tool.append_from(part.mesh, surface, place)
	return tool.commit()


func most() -> int:
	return 8


func _begin() -> void:
	var box := _shape.get_aabb()
	_skin.shader = load("res://magic/gold_shell.gdshader")
	_skin.set_shader_parameter("seed", randf() * 40.0)
	_skin.set_shader_parameter("thick", THICK)
	_skin.set_shader_parameter("middle", box.get_center())
	_skin.set_shader_parameter("low", box.position.y)
	_skin.set_shader_parameter("tall", box.size.y)
	var part := MeshInstance3D.new()
	part.mesh = _shape
	part.material_override = _skin
	part.custom_aabb = box.grow(0.1)
	add_child(part)
	var comes := create_tween()
	comes.tween_method(func(share: float) -> void: _skin.set_shader_parameter("grown", share), 0.0, 1.0, COMES_IN)
	comes.tween_callback(_glint.bind(box))
	_make_solid(box)


## The light runs over it once, from the ground up.
func _glint(box: AABB) -> void:
	for n in GLINTS:
		var at := box.position + box.size * Vector3(randf(), (n + randf()) / GLINTS, randf())
		get_tree().create_timer(0.09 * n, false).timeout.connect(_glint_at.bind(global_position + at))


func _glint_at(at: Vector3) -> void:
	Matter.current.add_child(Flecks.burst("twinkles, glass as gold", at, 0.5))


func _make_solid(box: AABB) -> void:
	_body.collision_layer = Matter.BIG
	_body.collision_mask = 0
	_body.set_meta("tags", tags())
	var shape := CollisionShape3D.new()
	if _inside:
		shape.shape = _shape.create_convex_shape(true, true)
		_body.add_collision_exception_with(_inside)
	else:
		var round_it := CapsuleShape3D.new()
		round_it.radius = WAIST
		round_it.height = box.size.y
		shape.shape = round_it
		shape.position.y = box.position.y + box.size.y * 0.5
	_body.add_child(shape)
	add_child(_body)
	let_out(_body, caster)


## A blow breaks it.
func shatter() -> void:
	Matter.current.add_child(Flecks.burst("splits, stone as gold, ice as gold", global_position + Vector3.UP * high * 0.3, clampf(high * 0.6, 0.5, 1.25)))
	finish()


## It melts from the top down, and is gold in the water for a moment.
func _end() -> void:
	_body.queue_free()
	var goes := create_tween()
	goes.tween_method(func(share: float) -> void: _skin.set_shader_parameter("grown", share), 1.0, 0.0, 0.7)
	goes.tween_callback(queue_free)
	_glint_at(global_position + Vector3.UP * 0.2)
