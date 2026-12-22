class_name Market
extends Node3D
## The writing table by the market cross, and everything on it.

const TABLE := Vector2(290, -16.5)
const TABLE_TOP := 0.762
const POSTS: Array[Vector2] = [Vector2(292.6, -13.5), Vector2(294.6, -13.5)]
const POST_HEIGHT := 1.2
## Things laid on the table: [item, x, z, turn], from the table's middle.
const LAID_OUT := [
	["plant", -0.58, -0.05, Vector3.ZERO], ["ink", -0.4, -0.05, Vector3.ZERO], ["book", -0.41, 0.18, Vector3(0, 0.12, 0)],
	["paper", -0.12, 0.12, Vector3.ZERO], ["quill", -0.035, 0.21, Vector3(0, -1.05, 1.5708)], ["shard_1", -0.18, -0.16, Vector3(0, 0.3, 0)], ["shard_2", -0.02, -0.12, Vector3(0, 2.2, 0)],
	["shard_3", 0.28, -0.16, Vector3(0, 2.6, 0)], ["shard_4", 0.12, 0.12, Vector3(0, 1.2, 0)],
	["slip", 0.3, 0.16, Vector3.ZERO], ["locket", 0.4, 0.24, Vector3(1.5708, 0, 0)], ["thread", 0.44, 0.06, Vector3.ZERO],
	["candle", 0.42, -0.2, Vector3.ZERO], ["lantern", 0.6, -0.05, Vector3.ZERO],
]
## How high above the table some start. The quill lies on the paper.
const LIFTED := {"quill": 0.04, "locket": 0.02}
## Without these there is no magic, so the table never stays empty of them.
const RESTOCKED := ["book", "quill", "ink", "paper", "thread"]
## Things on the ground: [item, place, turn].
const STOOD_OUT := [
	["chair", Vector2(290, -15.75), Vector3.ZERO], ["pail", Vector2(291.1, -15.9), Vector3(0, 0.4, 0)],
	["besom", Vector2(289.42, -15.72), Vector3(-0.42, 0, 0)],
]
## Fire baskets round the square and down Harbour Hill. They stand less than ten
## metres apart, so that a spell can leap from each to the next.
const FIRE_BASKETS: Array[Vector2] = [
	Vector2(297.5, -12.5), Vector2(304, -19.5), Vector2(305, -28.5), Vector2(300, -36.5), Vector2(291.5, -40.5), Vector2(282.5, -38), Vector2(276.5, -31),
	Vector2(276, -22), Vector2(281.5, -14.5), Vector2(283.6, -5.6), Vector2(288.4, 2.4), Vector2(293.8, 9.4), Vector2(289.0, 17.0), Vector2(295.4, 24.0), Vector2(292.6, 32.0),
]
## Anything else that was burnt or used up comes back once nobody is looking.
const AWAY := 40.0

@export var island: Island
@export var player: Player

var thread_tied := false
var _thread_line: MeshInstance3D
var _baskets: Array[Thing] = []
var _gaps: Array[Dictionary] = []
var _since_check := 0.0


func _ready() -> void:
	var table := StaticBody3D.new()
	table.name = "Table"
	table.collision_layer = Matter.BIG
	table.position = _on_ground(TABLE)
	table.set_meta("stuff", "wood")
	table.add_child(_model("table"))
	_block(table, Vector3(1.4, 0.04, 0.75), Vector3(0, 0.74, 0))
	for x: float in [-0.62, 0.62]:
		for z: float in [-0.295, 0.295]:
			_block(table, Vector3(0.06, 0.72, 0.06), Vector3(x, 0.36, z))
	add_child(table)
	for spot in POSTS:
		_add_post(spot)
	for item: Array in LAID_OUT:
		_lay_out(item)
	for item: Array in STOOD_OUT:
		_stand_out(item)
	for spot in FIRE_BASKETS:
		_baskets.append(_stand_basket(spot))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for n in 20:
		var spot := Vector2(288.5, -13.5) + Vector2.from_angle(rng.randf() * TAU) * 3.0 * sqrt(rng.randf())
		_place("leaf", _on_ground(spot) + Vector3.UP * 0.03, Vector3(0, rng.randf() * TAU, 0))


func _physics_process(delta: float) -> void:
	_since_check += delta
	if _since_check > 4.0 and not Matter.current.paused:
		_since_check = 0.0
		var away := player.global_position.distance_to(_on_ground(TABLE)) > AWAY
		for item: Array in LAID_OUT:
			if item[0].begins_with("shard") and Matter.current.total("jug") > 0:
				continue
			if (item[0] in RESTOCKED or away) and Matter.current.total(item[0]) == 0 and not (item[0] == "thread" and thread_tied):
				_lay_out(item)
		for item: Array in STOOD_OUT:
			if away and Matter.current.total(item[0]) == 0:
				_stand_out(item)
		for n in FIRE_BASKETS.size():
			var there := _on_ground(FIRE_BASKETS[n])
			var stands := is_instance_valid(_baskets[n]) and _baskets[n].facts.has("rooted")
			if not stands and player.global_position.distance_to(there) > AWAY:
				if is_instance_valid(_baskets[n]):
					Matter.current.remove(_baskets[n])
				_baskets[n] = _stand_basket(FIRE_BASKETS[n])


func _stand_basket(spot: Vector2) -> Thing:
	return _place("fire_basket", _on_ground(spot), Vector3(0, spot.x * 1.7, 0))


func _stand_out(item: Array) -> void:
	var thing := _place(item[0], _on_ground(item[1]), item[2])
	# The besom leans on the table until somebody takes it.
	thing.freeze = item[0] == "besom"


func _lay_out(item: Array) -> void:
	_place(item[0], _on_ground(TABLE) + Vector3(item[1], TABLE_TOP + LIFTED.get(item[0], 0.004), item[2]), item[3])


func _place(id: String, at: Vector3, turn: Vector3) -> Thing:
	var thing := Items.make(id)
	thing.position = at
	thing.rotation = turn
	thing.home = _on_ground(TABLE) + Vector3(0, TABLE_TOP + 0.05, 0)
	add_child(thing)
	return thing


func _on_ground(spot: Vector2) -> Vector3:
	return Vector3(spot.x, island.height_at(spot.x, spot.y), spot.y)


func _model(id: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = ItemModels.mesh(id)
	part.material_override = ItemModels.material()
	return part


func _block(body: StaticBody3D, size: Vector3, at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = at
	body.add_child(shape)


func _add_post(spot: Vector2) -> void:
	var post := StaticBody3D.new()
	post.collision_layer = Matter.BIG
	post.set_meta("stuff", "wood")
	post.position = _on_ground(spot)
	var part := MeshInstance3D.new()
	part.mesh = ItemModels.post(POST_HEIGHT)
	part.material_override = ItemModels.material()
	post.add_child(part)
	_block(post, Vector3(0.1, POST_HEIGHT, 0.1), Vector3(0, POST_HEIGHT / 2.0, 0))
	add_child(post)


# --- The red thread -------------------------------------------------------------

func near_posts(feet: Vector3) -> bool:
	var middle := _on_ground((POSTS[0] + POSTS[1]) / 2.0)
	return feet.distance_to(middle) < 2.2


func tie_thread() -> void:
	thread_tied = true
	var kit := MeshKit.new()
	var a := _on_ground(POSTS[0]) + Vector3.UP * (POST_HEIGHT - 0.08)
	var b := _on_ground(POSTS[1]) + Vector3.UP * (POST_HEIGHT - 0.08)
	var points := []
	var widths := []
	for n in 9:
		var t := n / 8.0
		# It sags a little, as a real thread would.
		points.append(a.lerp(b, t) + Vector3.DOWN * 0.07 * sin(t * PI))
		widths.append(0.006)
	kit.tube(points, widths, 5, Color("c03540"))
	for end: Vector3 in [a, b]:
		kit.loft([[end + Vector3.DOWN * 0.02, 0.078, 0.078], [end + Vector3.UP * 0.02, 0.078, 0.078]], 8, Color("a6323a"))
	_thread_line = MeshInstance3D.new()
	_thread_line.mesh = kit.commit(null, Shapes.flat(Color("c03540"), 1.0, true))
	add_child(_thread_line)


func untie_thread() -> void:
	thread_tied = false
	_thread_line.queue_free()


# --- Gaps that Threshold can shut -------------------------------------------------

## The gap under the crosshair, or the closest to it: {at, turn, wide, tall}, or empty.
func aimed_gap(aim: Aim, reach: float) -> Dictionary:
	if _gaps.is_empty():
		_find_archways()
	var gaps := _gaps.duplicate()
	if thread_tied:
		var a := _on_ground(POSTS[0])
		var b := _on_ground(POSTS[1])
		gaps.append({at = (a + b) / 2.0, turn = Basis.IDENTITY, wide = POSTS[0].distance_to(POSTS[1]) - 0.1, tall = POST_HEIGHT - 0.1})
	var best := {}
	var least := INF
	for gap: Dictionary in gaps:
		if aim.away(gap.at) > reach:
			continue
		var middle: Vector3 = gap.at + Vector3.UP * gap.tall / 2.0
		var to := middle - aim.eye
		var off := to.angle_to(aim.way)
		# Straight through the opening counts, however wide it is.
		if off < least and off < 0.12 + atan(gap.wide / 2.0 / to.length()):
			least = off
			best = gap
	return best


func _find_archways() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://town/town-plan.json"))
	for arch: Dictionary in plan.archways:
		var turn := TownPlan.turn(arch)
		for end: float in [-0.5, 0.5]:
			var at := Vector3(arch.x, 0, arch.z) + turn * Vector3(0, 0, end * (arch.depth - 0.4))
			at.y = island.height_at(at.x, at.z)
			_gaps.append({at = at, turn = turn, wide = arch.width - 0.6, tall = 3.0})
