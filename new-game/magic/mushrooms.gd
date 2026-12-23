class_name Mushrooms
extends Node3D
## Mushrooms that shoot up one after the other, the tallest in the middle. Whoever comes
## down on the cap of a big one is thrown up again, and so is any thing. They stay for good,
## until there are too many, and fire shrivels them.

const MOST := 8
## Seconds that each takes to pop up. See `_pop`.
const POPS := 0.3
## A cap reaches this far for each metre that it is high, and is this thick.
const CAP := 0.36
const DEEP := 0.2
const STEM := 0.062
## From this height on one is solid, and carries somebody, in metres.
const CARRIES := 0.55
## Metres a second that a cap throws up whoever comes down on it faster than this.
const THROWS := 7.0
const COMES_DOWN := 2.0
const SIDES := 10

static var all: Array[Mushrooms] = []
static var _skin: StandardMaterial3D

## How many, how tall the tallest is, how far round they stand, and seconds from one to the
## next.
var many := 5
var tall := 1.4
var reach := 1.2
var each := 0.11
## How many times stronger, for how high they throw.
var hard := 0
var player: Player

var _caps: Array[Dictionary] = []
var _falling := 0.0
var _going := false


## Those that a place is among.
static func at_spot(at: Vector3) -> Mushrooms:
	for those in all:
		if not those._going and Vector2(at.x - those.global_position.x, at.z - those.global_position.z).length() < those.reach + 0.2 and absf(at.y - those.global_position.y) < those.tall + 0.4:
			return those
	return null


func _ready() -> void:
	all.append(self)
	if all.size() > MOST:
		all[0].wither()
	Matter.current.heated.connect(_on_heated)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(global_position)
	for n in many:
		# The first is the tallest, in the middle, and the smaller ones stand round it.
		var out := Vector2.from_angle(n * 2.4 + dice.randf() * 0.5) * (0.0 if n == 0 else reach * dice.randf_range(0.5, 0.9))
		var from := global_position + Vector3(out.x, 1.0, out.y)
		var under := Matter.current.ray(from, from + Vector3.DOWN * 2.2, Matter.GROUND | Matter.BIG)
		if under.is_empty():
			continue
		var high := tall if n == 0 else tall * dice.randf_range(0.78, 0.9) * pow(0.8, n)
		_come_up(under.position, high, n * each, dice)


func _exit_tree() -> void:
	all.erase(self)


func _come_up(at: Vector3, high: float, wait: float, dice: RandomNumberGenerator) -> void:
	var one := MeshInstance3D.new()
	one.mesh = _mesh(high, dice.randf_range(0.85, 1.15))
	one.material_override = paint()
	one.top_level = true
	one.position = at
	one.rotation = Vector3(dice.randf_range(-0.1, 0.1), dice.randf() * TAU, dice.randf_range(-0.1, 0.1))
	one.scale = Vector3.ONE * 0.01
	add_child(one)
	var up := create_tween()
	up.tween_interval(maxf(wait, 0.001))
	up.tween_callback(func() -> void: add_child(Flecks.burst("spores", at, 0.5)))
	up.tween_method(func(k: float) -> void: _pop(one, k), 0.0, 4.0, POPS * 4.0)
	if high < CARRIES:
		return
	var body := StaticBody3D.new()
	body.collision_layer = Matter.GROUND
	body.collision_mask = 0
	body.top_level = true
	body.position = at
	body.rotation = one.rotation
	body.set_meta("tags", Reactions.tags("mushrooms"))
	body.set_meta("burns_by_itself", true)
	var springy := PhysicsMaterial.new()
	springy.bounce = 0.75
	body.physics_material_override = springy
	for part: Array in [[high * CAP * 0.86, high * DEEP * 0.8, high * (1.0 - DEEP * 0.4)], [high * STEM * 1.3, high * 0.8, high * 0.4]]:
		var shape := CollisionShape3D.new()
		var round_it := CylinderShape3D.new()
		round_it.radius = part[0]
		round_it.height = part[1]
		shape.shape = round_it
		shape.position.y = part[2]
		body.add_child(shape)
	# Nobody is shoved aside by one that comes up under them: it lifts them.
	up.parallel().tween_callback(func() -> void:
		if not _going:
			add_child(body)
			_lift(at, high)).set_delay(0.12)
	_caps.append({top = at + Vector3.UP * high, wide = high * CAP, body = body})


func _lift(at: Vector3, high: float) -> void:
	if player and Vector2(player.global_position.x - at.x, player.global_position.z - at.z).length() < high * CAP + 0.25 and player.global_position.y < at.y + high and player.global_position.y > at.y - 0.4:
		player.global_position.y = at.y + high + 0.02
		player.velocity.y = maxf(player.velocity.y, THROWS * 0.5)


## It shoots up a little too high, and sits. It is thin at first.
func _pop(one: MeshInstance3D, k: float) -> void:
	var high := 1.0 - exp(-4.5 * k) * cos(5.5 * k)
	one.scale = Vector3(minf(maxf(high, 0.02), 1.0 if k > 1.0 else 1.2), maxf(high, 0.02), minf(maxf(high, 0.02), 1.0 if k > 1.0 else 1.2))


## Whoever has just come down on a cap is thrown up.
func _physics_process(_delta: float) -> void:
	if player == null or Matter.current.paused:
		return
	if player.is_on_floor() and _falling > COMES_DOWN:
		for cap in _caps:
			var off: Vector3 = player.global_position - (cap.top as Vector3)
			if Vector2(off.x, off.z).length() < (cap.wide as float) and absf(off.y) < 0.35:
				player.velocity.y = THROWS * Cards.step_of(hard)
				add_child(Flecks.burst("spores", cap.top as Vector3, 0.6))
				break
	_falling = maxf(-player.velocity.y, 0.0)


func _on_heated(at: Vector3) -> void:
	if is_inside_tree() and at.distance_to(global_position) < reach + 0.4:
		add_child(Flecks.burst("hit fire", global_position + Vector3.UP * 0.2, 0.75))
		wither(1.2)


## They shrivel and sink back.
func wither(seconds := 2.0) -> void:
	if _going:
		return
	_going = true
	all.erase(self)
	for cap in _caps:
		if is_instance_valid(cap.body):
			(cap.body as Node).queue_free()
	_caps.clear()
	var back := create_tween().set_parallel()
	for one in get_children():
		if one is MeshInstance3D:
			back.tween_property(one, "scale", Vector3(0.4, 0.01, 0.4), seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	back.tween_interval(seconds)
	back.chain().tween_callback(queue_free)


static func paint() -> StandardMaterial3D:
	if _skin == null:
		_skin = StandardMaterial3D.new()
		_skin.albedo_texture = load("res://magic/mushroom.png")
		_skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_skin.roughness = 1.0
		_skin.metallic_specular = 0.0
	return _skin


## A stem and a cap. In the picture the top left quarter is the cap from above, the top
## right its underside, and the lower half the stem unrolled.
static func _mesh(high: float, plump: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := high * CAP
	var stem := high * STEM * plump
	# [how far out, how high] of the stem, from the foot up, and of the cap, from its rim up.
	var stalk := [[stem * 1.5, -0.05], [stem * 1.05, high * 0.2], [stem * 0.9, high * (1.0 - DEEP * 0.9)]]
	var cap := [[wide, high * (1.0 - DEEP)], [wide * 0.86, high * (1.0 - DEEP * 0.45)], [wide * 0.5, high * (1.0 - DEEP * 0.1)], [0.0, high]]
	for k in stalk.size() - 1:
		_ring(tool, stalk[k], stalk[k + 1], func(turn: float, share: float) -> Vector2: return Vector2(turn, 1.0 - 0.5 * (k + share) / (stalk.size() - 1)))
	for k in cap.size() - 1:
		_ring(tool, cap[k], cap[k + 1], func(turn: float, share: float) -> Vector2:
			var out := lerpf(cap[k][0], cap[k + 1][0], share) / wide
			return Vector2(0.25, 0.25) + Vector2.from_angle(turn * TAU) * out * 0.245)
	# Its underside is a flat ring from the stem to the rim.
	_ring(tool, [stem * 0.8, high * (1.0 - DEEP * 0.86)], cap[0], func(turn: float, share: float) -> Vector2:
		return Vector2(0.75, 0.25) + Vector2.from_angle(turn * TAU) * lerpf(stem / wide, 1.0, share) * 0.245)
	tool.generate_normals()
	return tool.commit()


## One band between two rings, seen from the outside. `at` gives the place in the picture for
## how far round and how far along the band.
static func _ring(tool: SurfaceTool, low: Array, top: Array, at: Callable) -> void:
	tool.set_smooth_group(0 if low[1] < top[1] else 1)
	for n in SIDES:
		var one := float(n) / SIDES
		var other := float(n + 1) / SIDES
		for corner: Array in [[one, 0.0], [other, 1.0], [one, 1.0], [one, 0.0], [other, 0.0], [other, 1.0]]:
			var turn := (corner[0] as float) * TAU
			var out := lerpf(low[0], top[0], corner[1])
			tool.set_uv(at.call(corner[0], corner[1]))
			tool.add_vertex(Vector3(cos(turn) * out, lerpf(low[1], top[1], corner[1]), sin(turn) * out))
