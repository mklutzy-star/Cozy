class_name Snowball
extends RigidBody3D
## Snow that has rolled itself into a ball. It goes the way that the spell sent it and from
## there on downhill, gets bigger with every metre, and takes along whatever is light enough
## and lies in its way. Against a wall it bursts, and against somebody too, which hurts nobody.
## See docs/research/leftovers.md.

## How far its rim is from its middle at first, and how much that grows for each metre.
const BEGINS := 0.17
const GROWS := 0.075
## How fast it sets off, in metres a second.
const PUSH := 3.4
## It bursts if it loses this much speed all at once.
const BURSTS := 2.2
## Kilos of a cubic metre of snow that has been pressed together.
const WEIGHS := 300.0
## It takes along what weighs no more than this, in kilos, and no more than so many things.
const TAKES := 12.0
const MOST_THINGS := 8
## Seconds that it stays, before Longer, and in which it melts.
const STAYS := 45.0
const MELTS_IN := 5.0
## Litres of water that the biggest one leaves.
const LEAVES := 6.0
## Seconds at rest until it lets go of what it holds.
const RESTS := 0.6
## Squares of snow stay on whoever it has burst on for so many seconds.
const DUSTS := 8.0
const RINGS := 9
const SIDES := 12

static var all: Array[Snowball] = []

## How big it gets.
var goal := 0.5
var caster: Player
var stays := STAYS

var _wide := BEGINS
var _shape := SphereShape3D.new()
var _look := MeshInstance3D.new()
var _skin := ShaderMaterial.new()
## What it has taken along: where each lies on it, and which layer it was on.
var _took: Dictionary[Thing, Transform3D] = {}
var _layers: Dictionary[Thing, int] = {}
var _speed := 0.0
var _age := 0.0
var _at_rest := 0.0
var _since_puff := 0.0
var _going := false


static func roll(spot: Acts.Spot, ground: Dictionary, wide: float) -> Snowball:
	var ahead := Vector3(spot.way.x, 0.0, spot.way.z)
	if ahead.length() < 0.1:
		ahead = spot.caster.facing() if spot.caster else Vector3.FORWARD
	var ball := Snowball.new()
	ball.goal = maxf(wide, BEGINS)
	ball.caster = spot.caster
	ball.stays = STAYS * spot.long
	ball.position = (ground.position as Vector3) + Vector3.UP * (BEGINS + 0.03)
	ball.linear_velocity = ahead.normalized() * PUSH
	spot.world.add_child(ball)
	return ball


func _ready() -> void:
	all.append(self)
	if all.size() > 4:
		all[0].burst()
	collision_layer = Matter.BIG
	collision_mask = Matter.GROUND | Matter.BIG | Matter.BARRIER
	continuous_cd = true
	angular_damp = 0.25
	linear_damp = 0.05
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.9
	set_meta("tags", Reactions.tags("snowball"))
	_shape.radius = _wide
	var shape := CollisionShape3D.new()
	shape.shape = _shape
	add_child(shape)
	_skin.shader = load("res://magic/snowball.gdshader")
	_skin.set_shader_parameter("seed", randf() * 40.0)
	_look.mesh = _ball()
	_look.material_override = _skin
	add_child(_look)
	_weigh()
	Matter.current.heated.connect(func(at: Vector3) -> void:
		if at.distance_to(global_position) < _wide + 0.5:
			_melt())


func _exit_tree() -> void:
	all.erase(self)
	_let_go()


func _weigh() -> void:
	mass = 4.19 * pow(_wide, 3.0) * WEIGHS
	_look.scale = Vector3.ONE * _wide
	_shape.radius = _wide


func _physics_process(delta: float) -> void:
	if Matter.current.paused or _going:
		return
	_age += delta
	if _age > stays or Matter.current.warmth_at(global_position) > 0.35:
		_melt()
		return
	var now := linear_velocity.length()
	if _speed - now > BURSTS:
		burst()
		return
	_speed = now
	if caster and caster.global_position.distance_to(global_position - Vector3.UP * _wide) < _wide + 0.35 and now > 0.8:
		Stuck.on(caster, "snow", DUSTS)
		burst()
		return
	var rolls := now > 0.15 and not Matter.current.ray(global_position, global_position + Vector3.DOWN * (_wide + 0.1), Matter.GROUND | Matter.BIG, [get_rid()]).is_empty()
	if rolls and _wide < goal:
		_wide = minf(_wide + now * delta * GROWS, goal)
		_weigh()
	_since_puff += delta * now
	if rolls and _since_puff > 0.7:
		_since_puff = 0.0
		get_parent().add_child(Flecks.burst("clods, earth as snow, soot as snow, sand as snow", global_position + Vector3.DOWN * _wide * 0.9, 0.2 + _wide * 0.5))
	if now > 0.3:
		_at_rest = 0.0
		_take_along()
	else:
		_at_rest += delta
		if _at_rest > RESTS:
			_let_go()
	for thing: Thing in _took:
		if is_instance_valid(thing) and thing.is_inside_tree():
			thing.global_transform = global_transform * _took[thing]


## Whatever it rolls over sticks to it.
func _take_along() -> void:
	for thing in Matter.current.things:
		if _took.size() >= MOST_THINGS:
			return
		if _took.has(thing) or not thing.is_inside_tree() or thing.freeze or thing.facts.has("rooted") or thing.mass > TAKES or thing.gap_to(global_position) > _wide + 0.06:
			continue
		_layers[thing] = thing.collision_layer
		thing.collision_layer = 0
		thing.freeze = true
		_took[thing] = global_transform.affine_inverse() * thing.global_transform


func _let_go() -> void:
	for thing: Thing in _took:
		if is_instance_valid(thing):
			thing.collision_layer = _layers[thing]
			thing.freeze = false
			if thing.is_inside_tree():
				thing.sleeping = false
				thing.linear_velocity = linear_velocity * 0.5 + (thing.global_position - global_position).normalized() * 1.2
	_took.clear()
	_layers.clear()


## It falls apart into loose snow, and that lies there.
func burst() -> void:
	if _going:
		return
	_going = true
	_let_go()
	var foot := Matter.current.ray(global_position, global_position + Vector3.DOWN * 3.0, Matter.GROUND)
	get_parent().add_child(Flecks.burst("bursts", global_position, clampf(_wide * 2.2, 0.5, 1.25)))
	if foot:
		Cover.lay(foot.position, "snow", 0.05, clampf(_wide * 2.4, 0.6, 1.3), 0.3, Cover.STAYS.snow * 0.5)
	queue_free()


## It gets smaller, and its water runs off.
func _melt() -> void:
	if _going:
		return
	_going = true
	freeze = true
	_let_go()
	var litres := LEAVES * pow(_wide / 0.5, 3.0)
	var was := _wide
	var goes := create_tween()
	goes.tween_method(func(share: float) -> void:
		_wide = was * share
		_weigh()
		global_position.y -= was / MELTS_IN * get_physics_process_delta_time(), 1.0, 0.12, MELTS_IN)
	for n in 14:
		goes.parallel().tween_callback(func() -> void:
			var out := Vector2.from_angle(randf() * TAU) * _wide
			Matter.current.water.add_drop(global_position + Vector3(out.x, 0.0, out.y), Vector3.ZERO, litres / 14.0)).set_delay(MELTS_IN * n / 14.0)
	goes.tween_callback(queue_free)


## A lumpy ball of one metre from its middle to its rim, in flat faces.
static func _ball() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var rows: Array[PackedVector3Array] = []
	for ring in RINGS + 1:
		var row := PackedVector3Array()
		var tilt := PI * ring / RINGS
		for side in SIDES:
			var turn := TAU * side / SIDES
			var out := Vector3(sin(tilt) * cos(turn), cos(tilt), sin(tilt) * sin(turn))
			row.append(out * (dice.randf_range(0.93, 1.07) if ring > 0 and ring < RINGS else 1.0))
		rows.append(row)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for ring in RINGS:
		for side in SIDES:
			var next := (side + 1) % SIDES
			for corner: Vector3 in [rows[ring][side], rows[ring][next], rows[ring + 1][side], rows[ring][next], rows[ring + 1][next], rows[ring + 1][side]]:
				tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()
