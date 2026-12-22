class_name Hands
extends Node
## Picking up, holding, pouring, putting down and aiming spells, all by the crosshair.

@export var player: Player
@export var hud: Hud
@export var market: Market
@export var caster: SpellCaster
@export var pages: PageCaster

const ARM := 2.5
## Things further than an arm's length are named up to here.
const SEEN := 6.0
## How far ahead of the feet things are put down and poured.
const AHEAD := 0.7
## A pool with this much ink in it is good to write with.
const INKY := 0.3

var _shown: Thing
var _near: Thing
## The door or window in reach, from DoorsAndWindows.pick.
var _fixture := {}
var _outlined: Array[Thing] = []
## What the held spell would act on, from SpellBook.target.
var _target := {}
var _aim_mark := AimMark.new()
var _pouring := false
var _stream: MeshInstance3D


func _ready() -> void:
	Inventory.current.changed.connect(_show_held)
	hud.act_pressed.connect(_on_act)
	hud.act_released.connect(_on_act_released)
	hud.act.slid.connect(func(by: Vector2) -> void:
		if player.aiming and not player.busy:
			player.look(by))
	hud.cancel.pressed.connect(_stop_aiming)
	add_child(_aim_mark)
	hud.take_pressed.connect(_on_take)
	hud.put_down.connect(_put_down)
	_stream = MeshInstance3D.new()
	_stream.material_override = Shapes.flat(Color("9fdcf2"))
	_stream.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_stream)


func _physics_process(delta: float) -> void:
	var held := Inventory.current.held()
	player.pointing = pages.in_hand() != null
	_point(held)
	hud.act.text = _act_name(held)
	hud.act.visible = hud.act.text != ""
	_pour(held, delta)
	player.model.right_hand.visible = player.stalk == null
	if not player.busy:
		player.model.stance = _stance(held)


func _stance(held: Thing) -> String:
	if held == null or player.stalk:
		return ""
	if player.aiming or player.pointing:
		return "point" if held.facts.has("page") else "cast"
	return "pour" if _pouring else held.facts.get("stance", "carry")


func _act_name(held: Thing) -> String:
	if player.busy or player.stalk:
		return ""
	if held == null:
		if _target.has("label") and not Wisp.all.is_empty():
			return "Send"
		if Whirlwind.current and Whirlwind.current.can_be_ridden():
			return "Ride"
		return "Untie" if market.thread_tied and market.near_posts(player.global_position) else ""
	if held.facts.has("inside"):
		return "Throw"
	if held.facts.has("page"):
		return "Stop" if player.pointing else "Cast"
	if held.facts.has("spell"):
		return "Wrap" if held.facts.wraps else "Cast"
	if held.id == "quill" or held.id == "book":
		return "Draw"
	if held.id == "thread" and market.near_posts(player.global_position) and not market.thread_tied:
		return "Tie"
	if held.facts.has("litres") and (held.litres > 0.02 or _pouring) and held.frozen <= 0.0:
		return "Pour"
	if held.id == "ink" and held.dips < int(held.facts.dips) and _is_by_ink():
		return "Fill"
	return "Put down"


## True with a pool of ink at their feet.
func _is_by_ink() -> bool:
	var feet := player.global_position
	for spot: Vector3 in [feet + player.facing() * AHEAD, feet]:
		if Matter.current.water.depth_at(spot) > Water.FILM * 0.4 and Matter.current.water.tint_at(spot).x > INKY:
			return true
	return false


func _on_act() -> void:
	if player.seat and player.seat.pose == "lie":
		player.get_up()
	match hud.act.text:
		"Wrap":
			caster.wrap_up(Inventory.current.held())
		"Cast", "Throw":
			player.aiming = true
			hud.cancel.visible = true
		"Stop":
			pages.in_hand().cast.stop()
		"Draw":
			pages.begin()
		"Send":
			var errand := _target.duplicate()
			if _target.things:
				errand.thing = _target.things[0]
			Wisp.all[0].send(errand)
		"Ride":
			Whirlwind.current.fetch()
		"Tie":
			var thread := Inventory.current.held()
			Inventory.current.lose(thread)
			market.tie_thread()
			hud.say("The thread is tied", "Now there's a gap that Threshold can shut.")
		"Untie":
			market.untie_thread()
			var thread := Items.make("thread")
			thread.position = player.global_position + Vector3.UP
			thread.home = thread.position
			market.add_child(thread)
			Inventory.current.take(thread)
		"Pour":
			_pouring = true
		"Fill":
			Inventory.current.held().fill_up()
			hud.say("The bottle is full", "The pool is as black as any ink.")
		"Put down":
			_put_down(Inventory.current.selected)


func _on_act_released() -> void:
	_pouring = false
	if not player.aiming:
		return
	var kept := hud.cancel.get_global_rect().has_point(hud.act.finger())
	_stop_aiming()
	if kept or player.busy:
		return
	if _target.has("why"):
		hud.say(_target.why, _target.hint)
	elif _target.has("casting"):
		pages.cast(Inventory.current.held(), _target)
	elif Inventory.current.held().facts.has("inside"):
		caster.throw(Inventory.current.held(), _target)
	else:
		caster.cast(Inventory.current.held(), _target)


func _stop_aiming() -> void:
	player.aiming = false
	hud.cancel.visible = false


# --- The crosshair -----------------------------------------------------------------

## Works out what the crosshair is on, for the hand and for a held spell.
func _point(held: Thing) -> void:
	_near = null
	_fixture = {}
	_target = {}
	var marked: Array[Thing] = []
	var spell: String = held.facts.get("spell", held.facts.get("inside", {}).get("spell", "")) if held else ""
	var outlines := {}
	hud.crosshair.visible = not player.casting and not hud.panel_open()
	if player.busy or player.stalk or hud.panel_open():
		hud.crosshair.show_target("", false)
	else:
		var aim := Aim.from(player)
		var seen := aim.pick(SEEN, func(t: Thing) -> bool: return not t.facts.has("fixed") and t.burning < 0.0)
		if seen and aim.away(seen.middle()) < ARM and not player.aiming:
			_near = seen
		elif not player.aiming:
			_fixture = Furnishings.pick(aim, DoorsAndWindows.pick(aim))
		if player.aiming and held and held.facts.has("page"):
			_target = pages.aim_at(held, aim)
			marked.assign(_target.things)
			outlines = _target
			hud.crosshair.show_target(_target.label, true, _target.color)
		elif spell and held.facts.get("wraps", false):
			hud.crosshair.show_target("Wrap it up", true, SpellBook.SPELLS[spell].color)
		elif spell:
			_target = SpellBook.target(spell, held.facts.sign, aim, market) if held.facts.has("sign") else _where_to_throw(aim)
			marked.assign(_target.get("things", []))
			hud.crosshair.show_target(_target.get("label", _target.get("why", "")), _target.has("label"), SpellBook.SPELLS[spell].color)
		elif held == null and _wisp_can_light(aim):
			spell = "fire"
			marked.assign(_target.things)
			hud.crosshair.show_target(_target.label, true, SpellBook.SPELLS.fire.color)
		elif _near:
			marked.append(_near)
			hud.crosshair.show_target(_near.facts.name, true)
		elif _fixture:
			hud.crosshair.show_target(_fixture.name, true)
		else:
			hud.crosshair.show_target(seen.facts.name + ", too far to reach" if seen else "", false)
	pages.show_outlines(outlines)
	if spell and _target.has("label"):
		_aim_mark.show_for(_target, SpellBook.SPELLS[spell].color)
	else:
		_aim_mark.clear()
	for thing in _outlined:
		if is_instance_valid(thing) and not marked.has(thing):
			thing.outline(false)
	for thing in marked:
		if not _outlined.has(thing):
			thing.outline(true)
	_outlined = marked
	var way_off := ""
	if player.stalk:
		way_off = "Let go"
	elif player.seat and _near == null and (_fixture.is_empty() or _fixture.action in ["Sit", "Lie down", "Kneel"]):
		way_off = "Get up"
	elif _near == null and _fixture.is_empty():
		if Whirlwind.current and Whirlwind.current.riding:
			way_off = "Step off"
		elif Beanstalk.under(player.global_position):
			way_off = "Down"
	hud.take.visible = _near != null or not _fixture.is_empty() or way_off != ""
	hud.take.text = way_off if way_off else _fixture.get("action", "Take")


func _where_to_throw(aim: Aim) -> Dictionary:
	var struck := aim.pick(Parcel.FAR, func(t: Thing) -> bool: return not t.id in SpellBook.TOO_SMALL)
	if struck:
		return {things = [struck] as Array[Thing], at = struck.middle(), label = "Throw it at the %s" % struck.facts.name.to_lower()}
	var there := aim.feet + (aim.point - aim.feet).limit_length(Parcel.FAR)
	return {things = [] as Array[Thing], at = there, normal = aim.hit.normal if aim.hit else Vector3.UP, wide = 0.4, label = "Throw it here"}


## With a wisp and empty hands: something it could be sent to set alight.
func _wisp_can_light(aim: Aim) -> bool:
	if Wisp.all.is_empty() or _fixture:
		return false
	_target = SpellBook.target("fire", "", aim, market)
	var burns: bool = _target.get("stuff", "") in ["wood", "soil", "lamp"] and not _target.get("lit", false)
	for thing: Thing in _target.things:
		burns = thing.burning < 0.0 and (Matter.BURNS_FOR.has(thing.facts.stuff) or thing.facts.has("wick")) and not thing.lit
	if not burns:
		_target = {}
	return burns


# --- Picking up ------------------------------------------------------------------

func _on_take() -> void:
	match hud.take.text:
		"Step off":
			if Whirlwind.current:
				Whirlwind.current.step_off()
			return
		"Let go":
			player.let_go()
			return
		"Get up":
			player.get_up()
			return
		"Down":
			var stalk := Beanstalk.under(player.global_position)
			if stalk:
				player.take_hold(stalk, true)
			return
	if _fixture and not _fixture.body.use(_fixture.leaf, player):
		hud.say("You're in the doorway", "Step out of the way first.")
	if _near == null:
		return
	var thing := _near
	_near = null
	_outlined.erase(thing)
	thing.outline(false)
	var title: String = thing.facts.name
	var words := thing.about()
	if thing.spell_on:
		thing.end_spell()
		hud.say("The spell ends", "You pulled its paper away.")
	elif Inventory.current.take(thing):
		hud.say(title, words)
	else:
		hud.say("Your bag is full")


# --- Holding -----------------------------------------------------------------------

func _show_held() -> void:
	var held := Inventory.current.held()
	if held == _shown and (held == null or held.look.get_parent() != held):
		return
	if is_instance_valid(_shown):
		_shown.return_look()
	_shown = held
	_pouring = false
	_stop_aiming()
	if held:
		held.lend_look(player.model.left_hand if held.facts.has("page") else player.model.right_hand)


func _put_down(slot: int) -> void:
	if player.busy:
		return
	if Inventory.current.slots[slot].facts.has("page"):
		pages.put_back(Inventory.current.slots[slot])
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
	if thing.id == "quill" or thing.id == "besom" or thing.id == "locket":
		# These don't stand up by themselves.
		thing.transform.basis *= Basis(Vector3.BACK, PI / 2.0)
		thing.position.y += 0.05
	elif thing.facts.has("limp"):
		thing.transform.basis *= Basis(Vector3.RIGHT, -PI / 2.0)
		thing.position.y += float(thing.facts.box.z) / 2.0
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
	var thirsty := SpellBook.nearest(player.global_position, player.facing(), 1.4, func(t: Thing) -> bool:
		return (t.facts.has("litres") and t.litres < t.facts.litres) or (t.facts.has("soil") and t.soil_water < t.facts.soil) or t.lit or t.burning >= 0.0)
	if thirsty:
		goal = thirsty.global_position + Vector3.UP * 0.12
	held.dribble += amount
	if held.dribble >= Water.DROP_LITRES or held.litres <= 0.0:
		Matter.current.water.pour(lip, goal, held.dribble, held.tint)
		held.dribble = 0.0
	_stream.mesh = _arc(lip, goal)
	if held.litres <= 0.0:
		_pouring = false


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
