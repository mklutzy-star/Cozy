class_name Mending
extends RefCounted
## Broken pieces that find each other again and become one jug.

const GOLD := Color("d99a63")
const PALE := Color("f0c98a")
## It takes this many pieces, and this many to be whole.
const LEAST := 3
const WHOLE := 4


## The pieces lift, turn and fly home along arcs, then become one jug.
static func mend(pieces: Array[Thing], world: Node3D, hud: Hud) -> void:
	if pieces.size() < LEAST:
		return
	var whole := pieces.size() >= WHOLE
	var slip := _slip()
	var patched := not whole and slip != null
	var spot := pieces[0].global_position
	var rest := Matter.current.ray(spot + Vector3.UP * 0.25, spot + Vector3.DOWN * 2.0, Matter.GROUND | Matter.BIG)
	if rest:
		spot = rest.position
	var fly := world.create_tween().set_parallel()
	for n in pieces.size():
		var piece := pieces[n]
		piece.freeze = true
		piece.collision_layer = 0
		var from := piece.global_transform
		fly.tween_method(func(t: float) -> void:
			if is_instance_valid(piece):
				var ease_in := smoothstep(0.0, 1.0, t)
				var to := Transform3D(Basis.IDENTITY, spot)
				piece.global_transform = from.interpolate_with(to, ease_in).translated(Vector3.UP * 0.35 * sin(t * PI)), 0.0, 1.0, 0.9).set_delay(n * 0.12)
	for piece in pieces:
		piece.look.add_child(Shapes.trail([Color("fff6da"), PALE, GOLD, GOLD.darkened(0.35)], 0.08, 0.35))
	await fly.finished
	for piece in pieces:
		if is_instance_valid(piece) and piece.is_inside_tree():
			Matter.current.remove(piece)
	var jug := Items.make("jug")
	jug.leaking = not whole and not patched
	jug.home = spot
	jug.position = spot + Vector3.UP * 0.005
	Matter.current.get_parent().add_child(jug)
	# The seams are white-hot where they met, and cool to gold.
	var seams := _seams(Color("ffffff"), 4 if whole or patched else 3)
	jug.look.add_child(seams)
	seams.create_tween().tween_property(seams.material_override, "albedo_color", PALE, 1.8).set_delay(0.3)
	world.add_child(Shapes.sparks(spot + Vector3.UP * 0.15, PALE, 26, 2.2, 0.7, 0.028, 3.0))
	world.add_child(Shapes.flash(spot + Vector3.UP * 0.3, GOLD, 2.4, 4.0, 0.5))
	if patched:
		Inventory.current.lose(slip)
		hud.say("The jug is whole", "Your slip filled the missing piece.")
	elif whole:
		hud.say("The jug is whole", "You can still see the cracks.")
	else:
		hud.say("The jug holds together", "One piece is missing, so it leaks. A pot of slip would fill the hole.")


## A pot of slip that they carry, if a fire hasn't baked it hard.
static func _slip() -> Thing:
	for thing in Inventory.current.slots:
		if thing and thing.id == "slip" and not thing.facts.has("baked"):
			return thing
	return null


## The other way round: a jug goes to pieces, and what was in it runs out. False for anything
## else, because nothing could put that together again. `hard` is how fast they fly apart.
static func break_up(jug: Thing, hard := 1.2) -> bool:
	if jug.id != "jug" or not jug.is_inside_tree():
		return false
	var world := jug.get_parent()
	var at := jug.middle()
	if jug.litres > 0.0:
		var drops := clampi(roundi(jug.litres * 12.0), 1, 24)
		for n in drops:
			Matter.current.water.add_drop(at, Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) * hard * 0.6, jug.litres / drops, jug.tint)
	for n in LEAST if jug.leaking else WHOLE:
		var piece := Items.make("shard_%d" % (n + 1))
		piece.transform = jug.transform
		piece.home = jug.home
		world.add_child(piece)
		var out := piece.middle() - at
		out.y = 0.0
		piece.linear_velocity = (out.normalized() + Vector3.UP * 0.7) * hard
		piece.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * hard * 2.0
	world.add_child(Shapes.sparks(at, GOLD, 14, hard * 1.6, 0.5, 0.02, 6.0))
	Matter.current.remove(jug)
	return true


## Pale lines down the jug where the pieces met.
static func _seams(color: Color, count: int) -> MeshInstance3D:
	const SIDE_ON: Array[Vector2] = [Vector2(0.071, 0.0), Vector2(0.087, 0.03), Vector2(0.102, 0.1), Vector2(0.097, 0.16), Vector2(0.062, 0.21), Vector2(0.052, 0.235), Vector2(0.063, 0.26)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in count:
		var turn := Basis(Vector3.UP, TAU * n / 4.0)
		var lefts := PackedVector3Array()
		var rights := PackedVector3Array()
		for k in SIDE_ON.size():
			var wobble := 0.006 * (1 if k % 2 else -1)
			lefts.append(turn * Vector3(SIDE_ON[k].x, SIDE_ON[k].y, wobble - 0.0018))
			rights.append(turn * Vector3(SIDE_ON[k].x, SIDE_ON[k].y, wobble + 0.0018))
		Shapes.strip(lefts, rights, tool)
	var seams := MeshInstance3D.new()
	seams.mesh = tool.commit()
	seams.material_override = Shapes.flat(color, 1.0, true)
	return seams
