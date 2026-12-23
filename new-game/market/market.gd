class_name Market
extends Node3D
## The table by the market cross with everything on it, the stand with the weapons beside it,
## and the fire baskets of the town.

const TABLE := Vector2(290, -16.5)
const TABLE_TOP := 0.762
## Things laid on the table: [item, x, z, turn], from the table's middle.
const LAID_OUT := [
	["plant", -0.55, -0.08, Vector3.ZERO], ["book", -0.2, 0.1, Vector3(0, 0.12, 0)], ["jug", 0.14, -0.12, Vector3(0, 0.6, 0)],
	["candle", 0.36, 0.12, Vector3.ZERO], ["lantern", 0.58, -0.06, Vector3.ZERO],
]
## The book will be needed, so the table never stays empty of it.
const RESTOCKED := ["book"]
## Things on the ground: [item, place, turn]. The straw man and the target are for whoever
## tries a weapon, with nothing between the target and the table.
const STOOD_OUT := [
	["chair", Vector2(290, -15.75), Vector3.ZERO], ["pail", Vector2(291.1, -15.9), Vector3(0, 0.4, 0)],
	["besom", Vector2(289.42, -15.72), Vector3(-0.42, 0, 0)],
	["dummy", Vector2(285.4, -16.0), Vector3(0, PI + 0.4, 0)], ["target", Vector2(295.0, -27.0), Vector3(0, PI - 0.2, 0)],
]
## Where the stand is, and how it is turned.
const STAND := Vector2(294.4, -15.9)
const STAND_TURN := -0.35
## The weapons on it: [item, place, turn], from the middle of its foot. The long ones lean on
## the rail at the back, the crossbow hangs there by its arms, and the short ones lie in front.
const RACKED := [
	["claymore", Vector3(-0.76, 1.277, -0.202), Vector3(0, -PI / 2.0, PI + 0.115)],
	["spear", Vector3(-0.36, 0.716, -0.136), Vector3(0, PI / 2.0, -0.113)],
	["bow", Vector3(0.16, 0.975, -0.157), Vector3(0, PI / 2.0, -0.113)],
	["crossbow", Vector3(0.66, 0.975, -0.197), Vector3(PI / 2.0, 0, 0)],
	["sword", Vector3(-0.06, 0.824, 0.19), Vector3(0, 0, PI / 2.0)],
	["mace", Vector3(-0.42, 0.835, 0.05), Vector3(0, 0, PI / 2.0 - 0.05)],
	["dagger", Vector3(0.36, 0.814, 0.14), Vector3(0, 0.2, PI / 2.0)],
	["gun", Vector3(0.62, 0.822, 0.15), Vector3(0, 1.0, PI / 2.0)],
]
## Fire baskets round the square and down Harbour Hill.
const FIRE_BASKETS: Array[Vector2] = [
	Vector2(297.5, -12.5), Vector2(304, -19.5), Vector2(305, -28.5), Vector2(296.5, -33.75), Vector2(291.5, -40.5), Vector2(282.5, -38), Vector2(276.5, -31),
	Vector2(276, -22), Vector2(281.5, -14.5), Vector2(283.6, -5.6), Vector2(288.4, 2.4), Vector2(293.8, 9.4), Vector2(289.0, 17.0), Vector2(295.4, 24.0), Vector2(292.6, 32.0),
]
## Anything else that was burnt or used up comes back once nobody is looking.
const AWAY := 40.0

@export var island: Island
@export var player: Player

var _stand := StaticBody3D.new()
var _baskets: Array[Thing] = []
var _since_check := 0.0


func _ready() -> void:
	var table := StaticBody3D.new()
	table.name = "Table"
	table.collision_layer = Matter.BIG
	table.position = _on_ground(TABLE)
	table.set_meta("tags", ["wood"])
	table.add_child(_model("table"))
	_block(table, Vector3(1.4, 0.04, 0.75), Vector3(0, 0.74, 0))
	for x: float in [-0.62, 0.62]:
		for z: float in [-0.295, 0.295]:
			_block(table, Vector3(0.06, 0.72, 0.06), Vector3(x, 0.36, z))
	add_child(table)
	_put_up_stand()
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
			if (item[0] in RESTOCKED or away) and _total(item[0]) == 0:
				_lay_out(item)
		for item: Array in STOOD_OUT:
			if away and _total(item[0]) == 0:
				_stand_out(item)
		for item: Array in RACKED:
			if away and _total(item[0]) == 0:
				_rack(item)
		for n in FIRE_BASKETS.size():
			var there := _on_ground(FIRE_BASKETS[n])
			if not is_instance_valid(_baskets[n]) and player.global_position.distance_to(there) > AWAY:
				_baskets[n] = _stand_basket(FIRE_BASKETS[n])


## How many of these there are, anywhere in the game.
func _total(id: String) -> int:
	return Matter.current.things.filter(func(thing: Thing) -> bool: return thing.id == id).size()


func _stand_basket(spot: Vector2) -> Thing:
	return _place("fire_basket", _on_ground(spot), Vector3(0, spot.x * 1.7, 0))


func _stand_out(item: Array) -> void:
	var thing := _place(item[0], _on_ground(item[1]), item[2])
	# The besom leans on the table until somebody takes it.
	if item[0] == "besom":
		thing.freeze = true


func _put_up_stand() -> void:
	_stand.name = "Stand"
	_stand.collision_layer = Matter.BIG
	_stand.position = _on_ground(STAND)
	_stand.rotation.y = STAND_TURN
	_stand.set_meta("tags", ["wood"])
	_stand.add_child(_model(ItemModels.FROM_ARMS + "weapon_stand", Items.ARMS))
	_block(_stand, Vector3(2.16, 0.035, 0.33), Vector3(0, 0.7825, 0.135))
	_block(_stand, Vector3(2.16, 0.1, 0.08), Vector3(0, 1.32, -0.265))
	_block(_stand, Vector3(2.08, 0.1, 0.29), Vector3(0, 0.15, -0.165))
	for x: float in [-1.0, 1.0]:
		_block(_stand, Vector3(0.08, 1.42, 0.08), Vector3(x, 0.71, -0.26))
		_block(_stand, Vector3(0.08, 0.8, 0.08), Vector3(x, 0.4, 0.235))
	add_child(_stand)
	for item: Array in RACKED:
		_rack(item)


## Nothing on the stand moves until somebody takes it.
func _rack(item: Array) -> void:
	var thing := _place(item[0], Vector3.ZERO, Vector3.ZERO)
	thing.transform = _stand.transform * Transform3D(Basis.from_euler(item[2] as Vector3), item[1] as Vector3)
	thing.freeze = true


func _lay_out(item: Array) -> void:
	_place(item[0], _on_ground(TABLE) + Vector3(item[1], TABLE_TOP + 0.004, item[2]), item[3])


func _place(id: String, at: Vector3, turn: Vector3) -> Thing:
	var thing := Items.make(id)
	thing.position = at
	thing.rotation = turn
	thing.home = _on_ground(TABLE) + Vector3(0, TABLE_TOP + 0.05, 0)
	add_child(thing)
	return thing


func _on_ground(spot: Vector2) -> Vector3:
	return Vector3(spot.x, island.height_at(spot.x, spot.y), spot.y)


func _model(id: String, paint: Texture2D = null) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = ItemModels.mesh(id)
	part.material_override = ItemModels.material(paint)
	return part


func _block(body: StaticBody3D, size: Vector3, at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = at
	body.add_child(shape)

