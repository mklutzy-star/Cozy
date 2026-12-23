class_name GlassWall
extends Left
## Sand that has melted as it flew, and stands there as a pane: wavy, thicker at its foot,
## green at its edges and full of bubbles, as glass is that nobody has polished. It can be
## seen through, and neither wind nor water nor anybody gets past it.

const THICK := 0.06
## Its foot is so many times as thick.
const FOOT := 2.4
## Squares of the pane across and up.
const ACROSS := 18
const UP := 14
## Seconds from the hit until it stands there, and until it is cold.
const STANDS_AFTER := 0.3
const COOLS := 3.2
## Whoever is this near to it is in it.
const NEAR := 0.42

var wide := 2.0
var tall := 1.75

var _skin := ShaderMaterial.new()


## It stands across the way of the spell, where the sand was.
static func stand(spot: Acts.Spot, its_wide: float, its_tall: float) -> bool:
	var ground := spot.below(4.0)
	if ground.is_empty() or spot.is_open_water():
		return false
	var storm := Cloud.over(spot.at)
	var at: Vector3 = storm.global_position if storm else ground.position
	var under := Matter.current.ray(at + Vector3.UP * 0.6, at + Vector3.DOWN * 1.5, Matter.GROUND)
	var ahead := Vector3(spot.way.x, 0.0, spot.way.z)
	if ahead.length() < 0.1:
		ahead = spot.caster.facing() if spot.caster else Vector3.FORWARD
	var pane := GlassWall.new()
	pane.what = "glass wall"
	pane.wide = its_wide
	pane.tall = Acts.room_over(at, its_tall, null, 0.0)
	pane.reach = its_wide * 0.5
	pane.high = pane.tall
	pane.caster = spot.caster
	pane.position = under.position if under else at
	pane.rotation.y = atan2(ahead.x, ahead.z)
	spot.world.add_child(pane)
	return true


func holds(at: Vector3) -> bool:
	var off := global_transform.affine_inverse() * at
	return absf(off.x) < wide * 0.5 + 0.2 and absf(off.z) < NEAR and off.y > -0.4 and off.y < tall + 0.3


func _begin() -> void:
	await get_tree().create_timer(STANDS_AFTER, false).timeout
	if not is_inside_tree():
		return
	var part := MeshInstance3D.new()
	part.mesh = _shape()
	_skin.shader = load("res://magic/glass_wall.gdshader")
	_skin.set_shader_parameter("tall", tall)
	_skin.set_shader_parameter("seed", randf() * 40.0)
	part.material_override = _skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	var body := StaticBody3D.new()
	body.collision_layer = Matter.BIG | Matter.BARRIER
	body.collision_mask = 0
	body.set_meta("tags", tags())
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, tall, THICK * 1.5)
	shape.shape = box
	shape.position.y = tall * 0.5
	body.add_child(shape)
	add_child(body)
	let_out(body, caster)
	var glow := Glow.new(Color("ff9a4a"), 2.2, 4.5)
	glow.position.y = tall * 0.5
	add_child(glow)
	var cools := create_tween()
	cools.tween_method(func(hot: float) -> void:
		_skin.set_shader_parameter("hot", hot)
		glow.energy = 2.2 * hot, 1.0, 0.0, COOLS)
	cools.tween_callback(glow.queue_free)
	Matter.current.water.recheck(AABB(global_position, Vector3.ZERO).grow(wide * 0.6))


## It falls to pieces.
func shatter() -> void:
	Matter.current.add_child(Flecks.burst("splits, stone as glass, ice as glass", global_position + Vector3.UP * 0.2, wide * 0.6, Vector3.UP, global_basis.z))
	finish()


func _end() -> void:
	Matter.current.add_child(Flecks.burst("glints", global_position, wide * 0.5))
	Matter.current.water.recheck.call_deferred(AABB(global_position, Vector3.ZERO).grow(wide * 0.6))
	queue_free()


## Two faces that are never quite even, and the edge all round between them. UV is in metres
## from the middle of its foot, and COLOR.r is 1 at the edge.
func _shape() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	var uneven := FastNoiseLite.new()
	uneven.seed = dice.randi()
	uneven.frequency = 0.9
	var faces: Array[Array] = [[], []]
	for side in 2:
		for row in UP + 1:
			for n in ACROSS + 1:
				var across := float(n) / ACROSS - 0.5
				var share := float(row) / UP
				var top := tall * (0.93 + 0.13 * uneven.get_noise_2d(across * wide * 1.3, 40.0))
				var x := across * wide * (1.0 + 0.09 * uneven.get_noise_2d(share * 2.0, 80.0 * signf(across)) * absf(across) * 2.0)
				var foot := lerpf(FOOT, 1.0, smoothstep(0.0, 0.16, share))
				# It runs down to a foot, and is round at its edge.
				var rim := clampf((0.5 - absf(across)) * 14.0, 0.0, 1.0) * clampf((1.0 - share) * 12.0, 0.0, 1.0)
				var deep := THICK * 0.5 * foot * lerpf(0.45, 1.0, sqrt(rim)) + 0.012 * uneven.get_noise_3d(across * wide * 2.2, share * tall * 2.2, side * 30.0)
				(faces[side] as Array).append(Vector3(x, share * top - 0.03, deep * (1.0 if side == 0 else -1.0)))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for side in 2:
		for row in UP:
			for n in ACROSS:
				var a := row * (ACROSS + 1) + n
				var b := a + 1
				var c := a + ACROSS + 1
				# Clockwise from in front of each face.
				for corner: int in ([a, c, b, b, c, c + 1] if side == 0 else [a, b, c, b, c + 1, c]):
					_corner(tool, faces[side][corner], 0.0)
	tool.set_smooth_group(-1)
	var round_it: Array[int] = []
	for row in UP + 1:
		round_it.append(row * (ACROSS + 1))
	for n in range(1, ACROSS + 1):
		round_it.append(UP * (ACROSS + 1) + n)
	for row in range(UP - 1, -1, -1):
		round_it.append(row * (ACROSS + 1) + ACROSS)
	for k in round_it.size() - 1:
		var one: Vector3 = faces[0][round_it[k]]
		var next: Vector3 = faces[0][round_it[k + 1]]
		var behind: Vector3 = faces[1][round_it[k]]
		var next_behind: Vector3 = faces[1][round_it[k + 1]]
		for at: Vector3 in [one, behind, next, next, behind, next_behind]:
			_corner(tool, at, 1.0)
	tool.generate_normals()
	return tool.commit()


func _corner(tool: SurfaceTool, at: Vector3, edge: float) -> void:
	tool.set_color(Color(edge, edge, edge))
	tool.set_uv(Vector2(at.x, at.y))
	tool.add_vertex(at)
