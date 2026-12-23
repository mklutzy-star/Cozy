extends "res://tests/in_town.gd"
## Fights with all eight weapons: every move of each, what a blow does to things, walls,
## tables and windows, where shots go, and the stand on the market where they are.
##
## godot --headless --fixed-fps 60 --path . -s tests/test_weapons.gd

const PARTS: Array[String] = ["moves", "buttons", "blows", "indoors", "shots", "market"]
## The second hand is seen to let go of a weapon if it is further than this from where it
## should be, in metres. The first one always has it.
const SLIPS := 0.03
## Jolt lets things sink this far into the ground.
const SINKS := 0.03

var _fighter: Fighter


## With names after "--", only those parts.
func _initialize() -> void:
	await _open_town()
	_fighter = (_town.get_node("Hands") as Hands).fighter
	for part in PARTS:
		if OS.get_cmdline_user_args().is_empty() or part in OS.get_cmdline_user_args():
			print(part)
			await call("_" + part)
	print("%d checks, %d failed" % [_checks, _bad])
	quit(1 if _bad else 0)


# --- The thumb on the button ----------------------------------------------------------------

func _arm(id: String) -> Thing:
	var weapon := Items.make(id)
	_town.add_child(weapon)
	Inventory.current.take(weapon)
	Inventory.current.select(Inventory.current.slots.find(weapon))
	await _wait(0.4)
	return weapon


func _disarm() -> void:
	Inventory.current.lose(Inventory.current.held())
	await _wait(0.3)


func _tap() -> void:
	_hud.act_pressed.emit()
	await _wait(0.06)
	_hud.act_released.emit()


func _hold(seconds: float) -> void:
	_hud.act_pressed.emit()
	await _wait(seconds)
	_hud.act_released.emit()


## Until they are at rest again.
func _done() -> void:
	await _until(func() -> bool: return _fighter.doing == Fighter.RESTS, 6.0)


## The end of the weapon, from the ground up.
func _tip_height() -> float:
	var tip := _tip()
	return tip.y - _ground(Vector2(tip.x, tip.z)).y


func _tip() -> Vector3:
	return _fighter.bearing.place.global_transform * _fighter._tip()


# --- Moves ---------------------------------------------------------------------------------

## What was seen while they fought: the names of the moves, how far the second hand was off the
## weapon at worst and in which move, and how far the tip was over the ground at least.
var _seen: Array[String] = []
var _slip := 0.0
var _slip_in := ""
var _lowest := INF


## Watches them until something is so, or until they are at rest.
func _watch(is_so: Callable) -> void:
	for frame in 240:
		await physics_frame
		if _fighter.doing == Fighter.RESTS or is_so.call():
			return
		var move := _fighter._move
		if _fighter.doing == Fighter.STRIKES and (_seen.is_empty() or _seen.back() != move.name):
			_seen.append(move.name)
		var short := _fighter.bearing.short[1 if _fighter.bearing.lefty else 0]
		if short > _slip:
			_slip = short
			_slip_in = move.name
		if not _fighter._shoots and not move.facts.has("slams"):
			_lowest = minf(_lowest, _tip_height())


## Every blow of the string with a press for each, and the first one again. The next is held
## until it is a charge.
func _moves() -> void:
	await _stand(_field(0))
	for id: String in Weapons.ALL:
		await _arm(id)
		var facts: Dictionary = Weapons.ALL[id]
		var wants: Array[String] = []
		for said: Dictionary in facts.string:
			wants.append(said.name)
		wants.append(wants[0])
		_seen.clear()
		_slip = 0.0
		_lowest = INF
		for n in wants.size():
			_hud.act_pressed.emit()
			await physics_frame
			await _watch(func() -> bool: return _fighter._time < 0.06 and not _fighter._wants)
			_hud.act_released.emit()
			await _watch(func() -> bool: return n < wants.size() - 1 and _fighter._time > (_fighter._move.facts.next as float) - 0.06)
		_hud.act_pressed.emit()
		await physics_frame
		await _watch(func() -> bool: return _fighter.charge() == 1.0)
		_hud.act_released.emit()
		await _watch(func() -> bool: return false)
		wants.append(wants[1])
		wants.append(facts.charge.name)
		check(_seen == wants, "%s: %s" % [id, ", ".join(_seen)])
		check(_slip < SLIPS, "   the other hand stays on it (%.1f cm off at worst, %s)" % [_slip * 100.0, _slip_in])
		if _lowest < INF:
			check(_lowest > -0.02, "   it doesn't go into the ground (%.0f cm over it at least)" % (_lowest * 100.0))
		await _done()
		await _disarm()


func _buttons() -> void:
	await _stand(_field(1))
	var sword := await _arm("sword")
	check(_hud.act.visible and _hud.act.text == "Attack" and _hud.lay.visible, "with a sword the button says \"%s\", and there is one to put it down" % _hud.act.text)
	await _tap()
	await _wait(0.1)
	check(_fighter.doing == Fighter.STRIKES, "a tap is a blow")
	await _done()
	await _wait(1.0)
	await _tap()
	await _tap()
	await _wait(0.32)
	check(_fighter._move.name == _fighter._string[1].name, "two taps are the first two blows (%s)" % _fighter._move.name)
	await _done()
	await _wait(1.0)
	await _tap()
	await _wait(0.05)
	check(_fighter._move.name == _fighter._string[0].name, "after a pause it starts over (%s)" % _fighter._move.name)
	await _done()
	await _wait(1.0)
	var glint := []
	_hud.act_pressed.emit()
	for frame in 90:
		await physics_frame
		for child in Matter.current.get_children():
			if child is Flecks and glint.is_empty():
				glint = [(child as Flecks).global_position.distance_to(_tip()), _fighter.charge()]
	check(_fighter.doing == Fighter.CHARGES and _hud.crosshair.charge == 1.0, "held down it charges, and the ring round the crosshair fills")
	check(glint.size() == 2 and glint[0] < 0.05 and glint[1] == 1.0, "the tip glints once it is full %s" % [glint])
	_hud.act_released.emit()
	await _wait(0.1)
	check(_fighter._move == _fighter._charge, "let go, it is the strong one (%s)" % _fighter._move.name)
	await _done()
	await _wait(1.0)
	var from := _player.global_position
	await _hold(0.25)
	await _wait(0.05)
	check(_fighter._move.name == _fighter._string[0].name, "let go too early, it is an ordinary blow")
	await _done()
	Input.action_press("walk_forward", 1.0)
	await _wait(0.6)
	var ran := _player.velocity.length()
	await _tap()
	await _wait(0.3)
	check(ran > 3.0 and _player.global_position.distance_to(from) > 1.0 and _fighter.thing == sword, "they run with it (%.1f m/s) and strike while they do" % ran)
	Input.action_release("walk_forward")
	await _done()
	_hud.act_pressed.emit()
	await _wait(0.1)
	Inventory.current.select(Inventory.current.slots.find(sword) + 1)
	await _wait(0.4)
	check(_fighter.thing == null and _fighter.doing == Fighter.RESTS and sword.mesh.visible, "with another place of the bag chosen in the middle of a blow, it is put away")
	_hud.act_released.emit()
	Inventory.current.lose(sword)


# --- Blows ---------------------------------------------------------------------------------

## What the weapon does to a pail that stands in front of them: how fast it goes off.
func _speed_of_pail(id: String, charged: bool, place: int) -> float:
	await _stand(_field(place))
	await _arm(id)
	var pail := _put("pail", _ground(_field(place) + Vector2(0, -1.3)))
	await _wait(0.5)
	await _look_at(pail.middle())
	if charged:
		await _hold((Weapons.ALL[id].fills as float) + 0.3)
	else:
		await _tap()
	var fastest := 0.0
	for frame in 80:
		await physics_frame
		fastest = maxf(fastest, pail.linear_velocity.length())
	await _done()
	Matter.current.remove(pail)
	await _disarm()
	return fastest


func _blows() -> void:
	var place := 2
	for id in ["dagger", "sword", "mace", "claymore", "spear"]:
		var by_tap := await _speed_of_pail(id, false, place)
		var by_charge := await _speed_of_pail(id, true, place + 1)
		check(by_tap > 0.8 and by_charge > 0.8, "%s: a pail flies off (%.1f m/s, charged %.1f m/s)" % [id, by_tap, by_charge])
		place += 2
	await _stand(_field(12))
	await _arm("sword")
	var straw_man := _put("dummy", _ground(_field(12) + Vector2(0, -1.3)))
	await _wait(0.4)
	await _look_at(straw_man.middle())
	await _tap()
	var sways := await _until(func() -> bool: return straw_man._lean.length() > 0.01, 0.6)
	await _done()
	check(sways and straw_man.is_inside_tree() and straw_man.linear_velocity.length() < 0.01, "a straw man sways and stays where he is")
	Matter.current.remove(straw_man)
	var jug := _put("jug", _ground(_field(12) + Vector2(0, -1.3)))
	await _wait(0.4)
	await _look_at(jug.middle())
	await _tap()
	await _done()
	check(not is_instance_valid(jug) or not jug.is_inside_tree(), "a jug breaks")
	check(Matter.current.things.any(func(one: Thing) -> bool: return one.id.begins_with("shard")), "and its pieces lie about")
	await _disarm()
	# All round them, for the claymore's whirl.
	await _stand(_field(13))
	await _arm("claymore")
	var pails: Array[Thing] = []
	for n in 4:
		var way := Vector2.from_angle(TAU * n / 4.0 + 0.3) * 1.35
		pails.append(_put("chair", _ground(_field(13) + way)))
	await _wait(0.5)
	await _hold((Weapons.ALL.claymore.fills as float) + 0.3)
	var hit := {}
	for frame in 80:
		await physics_frame
		for one in pails:
			if one.linear_velocity.length() > 0.8:
				hit[one] = true
	await _done()
	check(hit.size() >= 3, "the claymore's charge gets to what is all round (%d of 4 chairs)" % hit.size())
	for one in pails:
		Matter.current.remove(one)
	await _disarm()
	await _stand(_field(14))
	await _arm("mace")
	var candle := _put("pail", _ground(_field(14) + Vector2(0.9, -2.4)))
	await _wait(0.5)
	await _hold((Weapons.ALL.mace.fills as float) + 0.3)
	var up := 0.0
	for frame in 70:
		await physics_frame
		up = maxf(up, candle.linear_velocity.y)
	await _done()
	check(up > 0.4, "where the mace comes down, what stands beside it jumps (%.1f m/s)" % up)
	Matter.current.remove(candle)
	await _disarm()


# --- Indoors -------------------------------------------------------------------------------

## A free place to stand beside something on a table, as [feet, turn]. Empty if there is none.
func _beside(at: Vector3, away: float) -> Array:
	for n in 16:
		var spot := at + Vector3(away, 0, 0).rotated(Vector3.UP, TAU * n / 16.0)
		var floor_there := _hit(spot + Vector3.UP * 0.6, spot + Vector3.DOWN * 1.8)
		if floor_there.is_empty() or floor_there.normal.y < 0.9:
			continue
		var feet: Vector3 = floor_there.position
		var body := PhysicsShapeQueryParameters3D.new()
		var round_them := CapsuleShape3D.new()
		round_them.radius = 0.32
		round_them.height = 1.6
		body.shape = round_them
		body.transform.origin = feet + Vector3.UP * 0.95
		body.collision_mask = Matter.GROUND | Matter.BIG | Matter.SMALL
		if absf(at.y - feet.y - 0.85) < 0.3 and _town.get_world_3d().direct_space_state.intersect_shape(body, 1).is_empty() and Matter.current.ray(feet + Vector3.UP * 1.1, at, Matter.GROUND).is_empty():
			return [feet, atan2(feet.x - at.x, feet.z - at.z)]
	return []


## Stands them beside the first of these that can be got at, and points the crosshair at it.
func _go_to(model: String, away: float) -> Furnishings.Piece:
	for body in Furnishings.all:
		for piece in body.pieces:
			if piece.model != model or piece.gone:
				continue
			var at := piece.place * piece.box.get_center()
			var there := _beside(at, away)
			if there:
				await _stand(Vector2((there[0] as Vector3).x, (there[0] as Vector3).z), there[1] as float, (there[0] as Vector3).y + 0.05)
				await _look_at(at)
				return piece
	return null


func _indoors() -> void:
	await _arm("sword")
	var mug := await _go_to("mug", 1.1)
	check(mug != null and _hud.take.visible, "a mug on a table is under the crosshair (\"%s\")" % _hud.take.text)
	await _tap()
	await _done()
	check(mug.gone, "a sword gets to it")
	await _disarm()
	await _arm("gun")
	mug = await _go_to("mug", 1.7)
	var before := _things("furnishing_mug")
	await _tap()
	await _done()
	check(mug.gone and _things("furnishing_mug") == before, "a bullet breaks one, and nothing is left of it")
	await _disarm()
	await _arm("mace")
	mug = await _go_to("mug", 1.5)
	await _hold((Weapons.ALL.mace.fills as float) + 0.3)
	await _done()
	check(mug.gone, "the mace's charge gets another one off its table")
	await _disarm()
	# A wall, close by.
	await _arm("sword")
	var door := _a_door()
	var leaf: DoorsAndWindows.Leaf = door.leaf
	var across := (leaf.building.global_basis * leaf.across).normalized()
	var out := across.cross(Vector3.UP)
	var at: Vector3 = door.at
	var feet := Vector3.INF
	for way: Vector3 in [out, -out]:
		var spot := at + way * 0.95
		var down := _hit(spot, spot + Vector3.DOWN * 2.0)
		if down and feet == Vector3.INF:
			feet = down.position
	await _stand(Vector2(feet.x, feet.z), atan2(feet.x - at.x, feet.z - at.z), feet.y + 0.05)
	var behind := _put("pail", at + (at - feet) * Vector3(0.7, 0, 0.7) + Vector3.UP * 0.1)
	await _look_at(at)
	await _tap()
	var bounced := await _until(func() -> bool: return _fighter._bounces, 0.6)
	await _done()
	check(bounced and behind.linear_velocity.length() < 3.0 and leaf.swung == 0.0, "a shut door stops a sword")
	Matter.current.remove(behind)
	await _disarm()
	await _panes()


## Breaks a window from outside with a sword.
func _panes() -> void:
	await _arm("sword")
	for one in DoorsAndWindows.all:
		for leaf in one.leaves:
			if not leaf.tags.has("glass") or leaf.is_open or leaf.is_broken:
				continue
			var at := one.middle_of(leaf)
			var out := (one.global_basis * leaf.across).normalized().cross(Vector3.UP)
			for way: Vector3 in [out, -out]:
				var spot := at + way * 1.0
				var feet := _ground(Vector2(spot.x, spot.z))
				if absf(at.y - feet.y - 1.3) > 0.55 or _hit(Vector3(spot.x, at.y + 30.0, spot.z), feet + Vector3.UP * 0.3) or _hit(spot, at + way * 0.2):
					continue
				await _stand(Vector2(spot.x, spot.z), atan2(way.x, way.z))
				await _look_at(at)
				await _tap()
				await _done()
				check(leaf.is_broken, "a sword breaks a window")
				await _disarm()
				return
	check(false, "there is a window to break")


# --- Shots ---------------------------------------------------------------------------------

## If an arrow stays in what is there.
func _sticks(there: Dictionary) -> bool:
	Shot._stuck.clear()
	var at: Vector3 = there.position
	Shot.loose(Weapons.ALL.bow.shot as Dictionary, at + (there.normal as Vector3) * 1.5, at, 1.0)
	await _wait(0.3)
	return not Shot._stuck.is_empty()


func _shots() -> void:
	await _stand(_field(15))
	var target := _put("target", _ground(_field(15) + Vector2(0, -9)))
	target.rotation.y = PI
	await _wait(0.5)
	for id in ["bow", "crossbow"]:
		await _arm(id)
		for charged: bool in [false, true]:
			await _look_at(target.middle())
			var aim := Aim.from(_player)
			var there := _hit(aim.eye, aim.eye + aim.way * 30.0)
			Shot._stuck.clear() # Those of the checks before this one may go in the meantime.
			if charged:
				await _hold((Weapons.ALL[id].fills as float) + 0.3)
			else:
				await _tap()
			await _wait(0.7)
			var off := INF
			if Shot._stuck.size() == 1 and target.is_ancestor_of(Shot._stuck.back() as Node):
				var shaft: Node3D = Shot._stuck.back()
				off = (shaft.global_transform * Vector3(0, 0, -(Weapons.ALL[id].shot.tip as float) + Shot.DEEP)).distance_to(there.position as Vector3)
			check(off < 0.1, "%s%s: it sticks in the target where the crosshair was (%.0f cm off)" % [id, ", charged" if charged else "", off * 100.0])
			await _done()
		await _disarm()
	var gun := await _arm("gun")
	await _look_at(target.middle())
	var fired: Array[int] = []
	for n in 6:
		await _tap()
		await _wait(0.3)
		fired.append(gun.spent)
		if n < 5:
			await _done()
	check(fired == [1, 2, 3, 4, 5, 6], "the gun fires six times %s" % [fired])
	check(await _until(func() -> bool: return gun.spent == 0, 5.0), "and then it is loaded again")
	await _done()
	var shown := gun.badge()
	check(shown == "6", "the bag shows how many are in it (%s)" % shown)
	Matter.current.remove(target)
	check(await _sticks(_hit_on("table_long")) and not await _sticks(_hit_on_block("stone")), "an arrow sticks in a wooden table, and breaks on a stone house")
	await _stand(_field(16))
	var jug := _put("jug", _ground(_field(16) + Vector2(0, -9)))
	await _wait(0.4)
	await _look_at(jug.middle())
	await _tap()
	await _wait(0.5)
	check(not is_instance_valid(jug) or not jug.is_inside_tree(), "a bullet breaks a jug nine metres away")
	await _done()
	await _disarm()


# --- The market ----------------------------------------------------------------------------

func _on_stand(id: String) -> Thing:
	for one in Matter.current.things:
		if one.id == id and one.is_inside_tree():
			return one
	return null


func _market() -> void:
	var stand := _town.find_child("Stand", true, false) as Node3D
	var front := stand.global_position + stand.global_basis.z * 1.5
	for id: String in Weapons.ALL:
		var weapon := _on_stand(id)
		var spot := front + stand.global_basis.x * stand.to_local(weapon.middle()).x * 0.8
		await _stand(Vector2(spot.x, spot.z), stand.rotation.y)
		await _look_at(weapon.middle())
		await _wait(0.1)
		var offers: bool = _hud.take.visible and _hud.take.text == "Take" and _hud.crosshair.words == weapon.facts.name
		_hud.take_pressed.emit()
		await _wait(0.2)
		var slot := Inventory.current.slots.find(weapon)
		check(offers and slot >= 0, "%s: it can be taken off the stand" % weapon.facts.name)
		Inventory.current.select(slot)
		await _wait(0.4)
		var word := _hud.act.text
		var held := _fighter.thing == weapon
		await _stand(Vector2(288.0, -11.0), 0.0)
		_hud.put_down.emit(slot)
		await _wait(1.6)
		var low := INF
		for corner in weapon.mesh.mesh.get_faces():
			var there := weapon.mesh.global_transform * corner
			low = minf(low, there.y - _ground(Vector2(there.x, there.z)).y)
		check(held and word == ("Shoot" if Weapons.shoots(id) else "Attack") and low > -SINKS and low < 0.05 and weapon.linear_velocity.length() < 0.1, "   \"%s\", and put down it lies on the ground (%.1f cm over it)" % [word, low * 100.0])
		Matter.current.remove(weapon)
	await _stand(MEADOW)
	check(await _until(func() -> bool: return Weapons.ALL.keys().all(func(id: String) -> bool: return _on_stand(id) != null), 6.0), "all eight are there again when nobody is looking")
