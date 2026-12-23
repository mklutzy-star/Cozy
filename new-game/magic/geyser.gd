class_name Geyser
extends Left
## Steam that is shut in under the ground. A dome of water swells up between the stones of its
## vent, and then it bursts out, time after time, and takes whatever stands there up with it.
## What it brings up falls round it as real water. See docs/research/leftovers.md.

## Seconds that the water swells before each burst, so that nobody goes up without a warning,
## and that a burst carries what is on top of it.
const SWELLS := 0.7
const CARRIES := 1.7
## Seconds until whatever it takes up is as high as the water goes.
const UP_IN := 1.0
## How far the vent reaches, and the water round it, in metres.
const VENT := 0.42
const WETS := 1.1
const STONES := 9
const DROPS := 14
const GRAVITY := 9.8
## It puts out fires this much further than it wets.
const DOUSES := 0.5

## How fast the water comes up, in metres a second, and how high that is.
var speed := 8.0
var top := 3.3
## Seconds from one burst to the next, and how wide it carries.
var every := 4.0
var wide := 0.5
## Litres that every burst brings up.
var litres := 0.0
## How big its bursts are drawn.
var big := 1.0

var _skin: ShaderMaterial
var _steam: Flecks
## Seconds since the last burst began. The first one comes as soon as the water has swollen.
var _age := 0.0


static func open(spot: Acts.Spot, with: Dictionary) -> bool:
	var ground := spot.below(3.0)
	if ground.is_empty() or (ground.normal as Vector3).y < 0.7 or spot.is_open_water():
		return false
	var geyser := Geyser.new()
	geyser.what = "geyser"
	geyser.speed = with.speed
	geyser.top = (with.speed as float) * (with.speed as float) / (2.0 * GRAVITY)
	geyser.every = with.every
	geyser.wide = with.reach
	geyser.reach = VENT + 0.2
	geyser.high = 0.8
	geyser.big = spot.big_of("geyser")
	geyser.caster = spot.caster
	geyser.spell = spot.after_line(spot.lasts(with))
	geyser.position = ground.position
	geyser.basis = Shapes.upright_on(ground.normal)
	spot.world.add_child(geyser)
	return true


func most() -> int:
	return 4


func _begin() -> void:
	_age = every - SWELLS
	_skin = ShaderMaterial.new()
	_skin.shader = load("res://magic/geyser.gdshader")
	_skin.set_shader_parameter("seed", randf() * 40.0)
	for its: Array in [["stone_tones", "stone"], ["water_tones", "water"]]:
		var tones := PackedVector3Array()
		for tone: String in FleckRecipes.TONES[its[1]]:
			tones.append(Vector3(Color(tone).r, Color(tone).g, Color(tone).b))
		_skin.set_shader_parameter(its[0], tones)
	var part := MeshInstance3D.new()
	part.mesh = _vent()
	part.material_override = _skin
	add_child(part)
	# Its stones are pushed up out of the ground.
	part.position.y = -0.3
	create_tween().tween_property(part, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_steam = Flecks.lasting("vent", global_position + Vector3.UP * 0.05, 1.0)
	Matter.current.add_child(_steam)


func _physics_process(delta: float) -> void:
	if Matter.current.paused or is_over:
		return
	_age += delta
	if _age >= every:
		_age -= every
		_burst()
	_skin.set_shader_parameter("swells", clampf((_age - every + SWELLS) / SWELLS, 0.0, 1.0))
	if _age < CARRIES:
		_carry()


func _burst() -> void:
	Matter.current.add_child(Flecks.burst("geyser", global_position, big))
	Matter.current.douse_near(global_position, WETS + DOUSES)
	Matter.current.blown.emit(global_position, wide + 0.6, Vector3.UP * speed)
	if caster and is_instance_valid(caster) and caster.global_position.distance_to(global_position) < 9.0:
		caster.arm().shake(0.05)
	for n in DROPS if litres > 0.0 else 0:
		var out := Vector2.from_angle(randf() * TAU) * randf_range(0.4, 1.3)
		Matter.current.water.add_drop(global_position + Vector3.UP * 0.5, Vector3(out.x, randf_range(3.0, 5.5), out.y), litres / DROPS)


## How high up what it carries is now, over the vent. It trembles on the water up there.
func _height() -> float:
	var left := 1.0 - minf(_age / UP_IN, 1.0)
	return top * (1.0 - left * left) + 0.07 * sin(_age * 31.0) * smoothstep(0.5, 1.0, _age)


func _carry() -> void:
	var goal := global_position.y + _height()
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or thing.facts.has("rooted") or not _is_on_it(thing.middle(), thing.half_size() * 0.6):
			continue
		thing.freeze = false
		thing.sleeping = false
		var off := global_position - thing.global_position
		thing.linear_velocity = Vector3(off.x * 3.0, clampf((goal - thing.global_position.y) * 9.0, -1.0, speed * 1.2), off.z * 3.0)
		thing.angular_velocity = thing.angular_velocity.move_toward(Vector3(0.6, 2.4, 0.3), 0.3)
	if caster and is_instance_valid(caster) and _is_on_it(caster.global_position, 0.15) and caster.global_position.y < goal:
		if caster.stalk:
			caster.let_go()
		caster.velocity.y = maxf(caster.velocity.y, minf((goal - caster.global_position.y) * 9.0, speed * 1.2))


func _is_on_it(at: Vector3, more: float) -> bool:
	var off := at - global_position
	return Vector2(off.x, off.z).length() < wide + more and off.y > -0.4 and off.y < top + 0.8


## The water goes back down, and the stones after it.
func _end() -> void:
	_steam.finish()
	_skin.set_shader_parameter("swells", 0.0)
	var goes := create_tween()
	goes.tween_property(get_child(0), "position:y", -0.45, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	goes.tween_callback(queue_free)


# --- What it looks like -------------------------------------------------------------------------

## A ring of rough stones round a dark hole, and the water in it: a dome that the shader
## swells up. UV2.x is 0 for stone, 1 for the hole and 2 for the dome.
func _vent() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(global_position)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	tool.set_uv(Vector2.ZERO)
	tool.set_uv2(Vector2(0, 0))
	for n in STONES:
		var turn := TAU * (n + dice.randf_range(-0.2, 0.2)) / STONES
		var out := VENT * dice.randf_range(0.82, 1.0)
		var size := Vector3(dice.randf_range(0.10, 0.17), dice.randf_range(0.09, 0.2), dice.randf_range(0.09, 0.14))
		_add_stone(tool, Transform3D(Basis(Vector3.UP, -turn) * Basis(Vector3.BACK, dice.randf_range(0.1, 0.45)), Vector3(cos(turn) * out, size.y * 0.3, sin(turn) * out)), size, dice)
	tool.set_uv2(Vector2(1, 0))
	for n in 12:
		for corner: Array in [[n, 0.0], [n, 1.0], [n + 1, 1.0]]:
			tool.set_uv(Vector2(corner[1] as float, 0))
			tool.add_vertex(Vector3(cos(TAU * (corner[0] as int) / 12.0), 0, sin(TAU * (corner[0] as int) / 12.0)) * (corner[1] as float) * VENT * 0.86 + Vector3.UP * 0.02)
	tool.set_uv2(Vector2(2, 0))
	for ring in 4:
		for n in 12:
			for corner: Array in [[n, ring], [n + 1, ring + 1], [n, ring + 1], [n, ring], [n + 1, ring], [n + 1, ring + 1]]:
				var side := TAU * (corner[0] as int) / 12.0
				var up := (corner[1] as int) / 4.0
				tool.set_uv(Vector2((corner[0] as int) / 12.0, up))
				tool.add_vertex(Vector3(cos(side) * cos(up * PI / 2.0) * VENT * 0.8, sin(up * PI / 2.0), sin(side) * cos(up * PI / 2.0) * VENT * 0.8))
	tool.generate_normals()
	return tool.commit()


static func _add_stone(tool: SurfaceTool, at: Transform3D, size: Vector3, dice: RandomNumberGenerator) -> void:
	var points: Array[Vector3] = []
	for ring: Array in [[-1.0, 1.0], [0.35, 0.92], [1.0, 0.45]]:
		for n in 6:
			var side := TAU * n / 6.0
			points.append(at * (Vector3(cos(side) * (ring[1] as float), ring[0] as float, sin(side) * (ring[1] as float)) * size * dice.randf_range(0.85, 1.1)))
	points.append(at * Vector3(0, size.y * 1.08, 0))
	for n in 6:
		var next := (n + 1) % 6
		for k in 2:
			for corner: int in [k * 6 + n, k * 6 + next, k * 6 + 6 + n, k * 6 + next, k * 6 + 6 + next, k * 6 + 6 + n]:
				tool.add_vertex(points[corner])
		for corner: int in [12 + n, 12 + next, 18]:
			tool.add_vertex(points[corner])
