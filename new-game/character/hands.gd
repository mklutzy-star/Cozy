class_name Hands
extends Node
## Picking up, holding, pouring, putting down and opening the book, all by the crosshair.
## A weapon goes to the Fighter.

@export var player: Player
@export var hud: Hud
@export var market: Market
@export var book: BookInHand

const ARM := 2.5
## Things further than an arm's length are named up to here.
const SEEN := 6.0
## How far ahead of the feet things are put down and poured.
const AHEAD := 0.7
## They pour into a vessel this near, and no further to the side than this, in radians.
const POURS_TO := 1.4
const ASIDE := 0.9

var _shown: Thing
var _near: Thing
## The door or window in reach, from DoorsAndWindows.pick.
var _fixture := {}
var _outlined: Thing
var _pouring := false
var _stream: MeshInstance3D

@onready var fighter := Fighter.new(player, hud)


func _ready() -> void:
	Inventory.current.changed.connect(_show_held)
	hud.act_pressed.connect(_on_act)
	hud.act_released.connect(_on_act_released)
	hud.take_pressed.connect(_on_take)
	hud.put_down.connect(_put_down)
	hud.act.slid.connect(_on_act_slid)
	add_child(fighter)
	_stream = MeshInstance3D.new()
	_stream.material_override = Shapes.flat(Color("9fdcf2"))
	_stream.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_stream)


func _physics_process(delta: float) -> void:
	var held := Inventory.current.held()
	_point()
	hud.act.text = _act_name(held)
	hud.act.visible = hud.act.text != ""
	hud.lay.visible = fighter.thing != null and hud.act.visible
	_pour(held, delta)
	if not player.busy:
		player.model.stance = _stance(held)


func _stance(held: Thing) -> String:
	if held == null or fighter.thing:
		return ""
	return "pour" if _pouring else held.facts.get("stance", "carry")


func _act_name(held: Thing) -> String:
	if player.busy or held == null:
		return ""
	if held.id == "book":
		return "Open"
	if fighter.thing:
		return fighter.word()
	if held.facts.has("litres") and (held.litres > 0.02 or _pouring) and held.frozen <= 0.0:
		return "Pour"
	return "Put down"


func _on_act() -> void:
	if player.seat and (player.seat.pose == "lie" or fighter.thing):
		player.get_up()
	if fighter.thing:
		fighter.press()
		return
	match hud.act.text:
		"Open":
			book.open()
		"Pour":
			_pouring = true
		"Put down":
			_put_down(Inventory.current.selected)


func _on_act_released() -> void:
	_pouring = false
	fighter.let_go()


## With a weapon, the thumb that holds the button looks around as well.
func _on_act_slid(by: Vector2) -> void:
	if fighter.thing and not player.busy:
		player.look(by)


# --- The crosshair -----------------------------------------------------------------

## Works out what the crosshair is on, for the hand.
func _point() -> void:
	_near = null
	_fixture = {}
	hud.crosshair.visible = not hud.panel_open()
	if player.busy or hud.panel_open():
		hud.crosshair.show_target("", false)
	else:
		var aim := Aim.from(player)
		var seen := aim.pick(SEEN, func(t: Thing) -> bool: return not t.facts.has("fixed") and t.burning < 0.0)
		if seen and aim.away(seen.middle()) < ARM:
			_near = seen
		else:
			_fixture = Furnishings.pick(aim, DoorsAndWindows.pick(aim))
		if _near:
			hud.crosshair.show_target(_near.facts.name, true)
		elif _fixture:
			hud.crosshair.show_target(_fixture.name, true)
		else:
			hud.crosshair.show_target(seen.facts.name + ", too far to reach" if seen else "", false)
	if is_instance_valid(_outlined) and _outlined != _near:
		_outlined.outline(false)
	if _near and _outlined != _near:
		_near.outline(true)
	_outlined = _near
	var gets_up: bool = not player.seat.is_empty() and _near == null and (_fixture.is_empty() or _fixture.action in ["Sit", "Lie down", "Kneel"])
	hud.take.visible = _near != null or not _fixture.is_empty() or gets_up
	hud.take.text = "Get up" if gets_up else _fixture.get("action", "Take")


# --- Picking up ------------------------------------------------------------------

func _on_take() -> void:
	if hud.take.text == "Get up":
		player.get_up()
		return
	if _fixture and not _fixture.body.use(_fixture.leaf, player):
		hud.say("You're in the doorway", "Step out of the way first.")
	if _near == null:
		return
	var thing := _near
	_near = null
	thing.outline(false)
	var title: String = thing.facts.name
	var words := thing.about()
	if Inventory.current.take(thing):
		hud.say(title, words)
	else:
		hud.say("Your bag is full")


# --- Holding -----------------------------------------------------------------------

func _show_held() -> void:
	var held := Inventory.current.held()
	if held == _shown and (held == null or held.look.get_parent() != held):
		return
	fighter.lay_down()
	if is_instance_valid(_shown):
		_shown.return_look()
	_shown = held
	_pouring = false
	if held and Weapons.has(held.id):
		fighter.take_up(held)
	elif held:
		held.lend_look(player.model.right_hand)


func _put_down(slot: int) -> void:
	if player.busy:
		return
	var feet := player.global_position
	var spot := feet + player.facing() * AHEAD
	var chest := feet + Vector3.UP * 1.1
	var wall := Matter.current.ray(chest, Vector3(spot.x, chest.y, spot.z), Matter.GROUND | Matter.BARRIER)
	if wall:
		spot = feet + player.facing() * maxf(chest.distance_to(wall.position) - 0.25, 0.0)
	var from := Vector3(spot.x, feet.y + 1.3, spot.z)
	var hit := Matter.current.ray(from, from + Vector3.DOWN * 3.0, Matter.GROUND | Matter.SMALL | Matter.BIG)
	var thing := Inventory.current.let_go(slot)
	_show_held()
	thing.return_look()
	var turn := player.model.global_rotation.y
	thing.transform = Transform3D(Basis(Vector3.UP, turn), (hit.position if hit else from) + Vector3.UP * 0.02)
	if thing.facts.has("lies"):
		# It doesn't stand up by itself. Its middle goes where they put it.
		thing.transform.basis *= Basis(Vector3.BACK, PI / 2.0)
		var middle := thing.basis * thing.mesh.mesh.get_aabb().get_center()
		thing.position += Vector3(-middle.x, 0.05, -middle.z)
	thing.linear_velocity = Vector3.ZERO
	thing.angular_velocity = Vector3.ZERO
	market.add_child(thing)
	thing.reset_physics_interpolation()


# --- Pouring -----------------------------------------------------------------------

func _pour(held: Thing, delta: float) -> void:
	var able := _pouring and held != null and held.facts.has("litres") and held.litres > 0.0 and held.frozen <= 0.0 and not player.busy
	player.model.tilt = move_toward(player.model.tilt, 1.75 if able else 0.0, delta * 5.0)
	_stream.visible = able and player.model.tilt > 1.3
	if not _stream.visible:
		return
	var rate := clampf(held.facts.litres / 5.0, 0.8, 2.0)
	var amount := minf(rate * delta, held.litres)
	held.set_water(held.litres - amount)
	hud.refresh()
	var lip := held.look.global_transform * Vector3(0, held.facts.drum.y, 0)
	var goal := player.global_position + player.facing() * AHEAD
	# Aims for whatever in front could use the water.
	var thirsty := _nearest_thirsty()
	if thirsty:
		goal = thirsty.global_position + Vector3.UP * 0.12
	held.dribble += amount
	if held.dribble >= Water.DROP_LITRES or held.litres <= 0.0:
		Matter.current.water.pour(lip, goal, held.dribble, held.muddy)
		held.dribble = 0.0
	_stream.mesh = _arc(lip, goal)
	if held.litres <= 0.0:
		_pouring = false


## Whatever is close in front of them, and can hold water or be put out by it.
func _nearest_thirsty() -> Thing:
	var best: Thing = null
	var least := INF
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or not (thing.facts.has("litres") and thing.litres < thing.facts.litres or thing.facts.has("soil") and thing.soil_water < thing.facts.soil or thing.lit or thing.burning >= 0.0):
			continue
		var way := thing.global_position - player.global_position
		if absf(way.y) > 2.0:
			continue
		way.y = 0.0
		var aside := way.angle_to(player.facing()) if way.length() > 0.35 else 0.0
		var score := way.length() + aside * 1.5
		if way.length() < POURS_TO and aside < ASIDE and score < least:
			least = score
			best = thing
	return best


## A stream of water falling in a curve, always facing the camera.
func _arc(from: Vector3, to: Vector3) -> ArrayMesh:
	var lefts := PackedVector3Array()
	var rights := PackedVector3Array()
	var eye := get_viewport().get_camera_3d().global_position
	for n in 9:
		var t := n / 8.0
		var point := from.lerp(to, t)
		point.y = lerpf(from.y, to.y, t * t)
		var side := (to - from).cross(eye - point).normalized() * lerpf(0.022, 0.012, t)
		lefts.append(point - side)
		rights.append(point + side)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	Shapes.strip(lefts, rights, tool)
	return tool.commit()
