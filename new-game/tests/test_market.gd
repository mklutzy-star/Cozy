extends "res://tests/in_town.gd"
## The market on the square: what is out at which hour, what stops people and arrows, the
## places where they stand, the pigeons and the kite.
##
## godot --headless --fixed-fps 60 --path . -s tests/test_market.gd

const STALLS := 23
const EVERY_DAY: Array[String] = ["stall_bread", "stall_fish", "stall_greens", "stall_apples", "stall_cheese", "stall_pies", "stall_flowers", "stall_candles"]

var _market: MarketDay
var _birds: MarketBirds
var _places: Dictionary
var _parts: Dictionary


func _initialize() -> void:
	await _open_town()
	_market = _town.get_node("MarketDay")
	_birds = _town.get_node("MarketBirds")
	_places = MarketDay.DATA.data.places
	_parts = MarketDay.DATA.data.parts
	_the_list()
	await _the_hours()
	await _the_ways()
	await _the_room()
	await _the_arrows()
	await _the_cross()
	await _the_pigeons()
	await _the_kite()
	print("%d checks, %d failed" % [_checks, _bad])
	quit(1 if _bad else 0)


func _at_time(day: String, hours: float) -> void:
	_market.day = day
	_market.hours = hours
	await _wait(0.1)


## The stalls that have this out: their goods, or their awning.
func _with(what: String) -> Array:
	return _parts.keys().filter(func(part: String) -> bool: return part.begins_with("stall_") and part.ends_with("-" + what) and _market.is_out(part)).map(func(part: String) -> String: return part.get_slice("-", 0))


func _the_list() -> void:
	var model := MarketDay.PARTS.instantiate()
	var made: Array = model.find_children("*", "MeshInstance3D", true, false).map(func(part: Node) -> String: return String(part.name))
	model.free()
	var missing: Array = _parts.keys().filter(func(part: String) -> bool: return not part in made)
	check(missing.is_empty() and _parts.size() + 3 == made.size(), "%d parts are in the list and in the model, and three birds %s" % [_parts.size(), missing])
	check(_places.keys().filter(func(id: String) -> bool: return id.begins_with("stall_")).size() == STALLS, "%d stalls" % STALLS)
	var bare: Array = _parts.keys().filter(func(part: String) -> bool: return (_parts[part].tags as Array).any(func(word: String) -> bool: return Tags.kind_of(word) == "") or (_parts[part].tags as Array).is_empty())
	check(bare.is_empty(), "every part says what it is made of, in words of the game %s" % [bare])


func _the_hours() -> void:
	await _at_time("saturday", 11.0)
	check(_with("goods").size() == STALLS and _with("awning").size() == STALLS, "Saturday 11:00: all %d stalls sell" % _with("goods").size())
	check(_market.is_out("glove_pole-glove"), "and the glove is up")
	var meshes := _market.get_children().filter(func(child: Node) -> bool: return child is MeshInstance3D and (child as MeshInstance3D).mesh != null).size()
	check(meshes <= 20, "all of it is drawn as %d meshes" % meshes)
	await _at_time("saturday", 5.0)
	check(_with("goods").is_empty() and _with("awning").is_empty(), "Saturday 5:00: nothing is out yet")
	await _at_time("weekday", 9.0)
	var weekday := _with("goods")
	weekday.sort()
	var every_day := EVERY_DAY.duplicate()
	every_day.sort()
	check(weekday == every_day, "Weekday 9:00: only the %d everyday stalls sell" % weekday.size())
	check(not _market.is_out("glove_pole-glove"), "and the glove is down")
	await _at_time("sunday", 11.0)
	check(_with("goods").is_empty() and _with("rolled").size() == EVERY_DAY.size(), "Sunday: nothing is sold, and %d awnings are rolled up" % _with("rolled").size())
	var wrong: Array[String] = []
	for day in ["weekday", "saturday", "sunday"]:
		for quarter in 96:
			_market.day = day
			_market.hours = quarter / 4.0
			for id: String in _places:
				if id.begins_with("stall_") and _parts.has(id + "-awning"):
					if _market.is_out(id + "-goods") and not (_market.is_out(id + "-awning") and _market.is_out(id + "-frame")):
						wrong.append("%s %s %.2f" % [id, day, quarter / 4.0])
					if _parts.has(id + "-rolled") and _market.is_out(id + "-rolled") == _market.is_out(id + "-awning"):
						wrong.append("%s %s %.2f rolled" % [id, day, quarter / 4.0])
	check(wrong.is_empty(), "goods never lie in the air, and an awning is either out or rolled up %s" % [wrong])


func _the_ways() -> void:
	await _at_time("saturday", 11.0)
	await _wait(0.2)
	var body := CapsuleShape3D.new()
	body.radius = 0.26
	body.height = 1.5
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = body
	ask.collision_mask = Matter.GROUND | Matter.BIG
	var tight: Array[String] = []
	var spots := 0
	for id: String in _places:
		for n in (_places[id].spots as Array).size():
			spots += 1
			ask.transform = Transform3D(Basis(), _market.spot(id, n).origin + Vector3.UP * 0.86)
			if not root.world_3d.direct_space_state.intersect_shape(ask, 1).is_empty():
				tight.append("%s#%d" % [id, n])
	check(tight.is_empty(), "there is room to stand at all %d places %s" % [spots, tight])
	var touching: Array[String] = []
	for shape: CollisionShape3D in _market.find_children("*", "CollisionShape3D", true, false):
		if shape.disabled:
			continue
		ask.shape = shape.shape
		ask.transform = shape.global_transform
		ask.collision_mask = Matter.SMALL | Matter.BIG
		ask.exclude = [(shape.get_parent() as StaticBody3D).get_rid()]
		for hit in root.world_3d.direct_space_state.intersect_shape(ask):
			touching.append("%s and %s" % [shape.get_parent().name, (hit.collider as Node).name])
	check(touching.is_empty(), "no stall stands in another, or in a fire basket, the table or the weapon stand %s" % [touching])
	await _stand(Vector2(290, -12))
	await _walk(Vector3(-1, 0, -0.9), 3.0)
	check(_player.global_position.distance_to(_ground(Vector2(290, -12))) > 3.0, "the detective walks from the start into the market")
	# What isn't there stops nobody.
	await _at_time("sunday", 11.0)
	await _wait(0.2)
	ask.shape = body
	ask.transform = Transform3D(Basis(), _ground(Vector2(296.2, -9.4)) + Vector3.UP * 0.9)
	check(root.world_3d.direct_space_state.intersect_shape(ask, 1).is_empty(), "on Sunday the ale cart is gone, for feet as well")


## Nobody is walled in when a stall goes up in the place where they stand.
func _the_room() -> void:
	await _at_time("sunday", 11.0)
	var frame: CollisionShape3D = _market._shapes["stall_ribbons-frame"][0]
	var at := _market.place("stall_ribbons") * Vector3(1.2, 0.0, 0.5)
	await _stand(Vector2(at.x, at.z))
	await _at_time("saturday", 11.0)
	await _wait(0.5)
	check(frame.disabled and not _market._shown["west-goods"].has("stall_ribbons-goods"), "a stall is not put up where somebody stands")
	check(_market._shown["west-goods"].has("stall_bread-goods"), "its neighbour is")
	var before := _player.global_position
	await _walk(Vector3(1, 0, 0), 1.5)
	await _wait(0.5)
	check(_player.global_position.distance_to(before) > 1.5 and not frame.disabled and _market._shown["west-goods"].has("stall_ribbons-goods"), "it goes up when they have stepped aside")


## An arrow stays in a stall, and goes with it.
func _the_arrows() -> void:
	await _at_time("saturday", 11.0)
	await _stand(Vector2(290, -12))
	var stall := _market.place("stall_ribbons")
	var post := stall * Vector3(-1.3, 1.3, 0.62)
	Shot.loose(Weapons.ALL.bow.shot as Dictionary, post + stall.basis.z * 4.0 + Vector3.UP * 0.3, post, 1.0)
	await _wait(0.5)
	var arrow: Variant = Shot._stuck.back() if Shot._stuck else null
	check(arrow != null and _market.get_node("StallRibbons").is_ancestor_of(arrow as Node), "an arrow sticks in the post of a stall")
	await _at_time("sunday", 11.0)
	check(not is_instance_valid(arrow), "and doesn't hang in the air when the stall is gone")


func _the_cross() -> void:
	await _at_time("saturday", 11.0)
	await _stand(Vector2(290, -19.6))
	await _walk(Vector3(0, 0, -1), 3.2)
	var up := _player.global_position.y - _island.height_at(290.0, -25.0)
	check(up > 0.6 and up < 1.2, "the detective walks up the steps of the cross (%.2f m)" % up)
	check(absf(_market.spot("market_cross", 0).origin.y - _market.place("market_cross").origin.y - 0.88) < 0.01, "and the market keeper has his place up there, at the bell")


func _the_pigeons() -> void:
	await _stand(Vector2(270, -6))
	await _at_time("saturday", 10.99)
	await _wait(25.0)
	check(not _birds.aloft, "the pigeons eat")
	_market.hours = 11.01
	await _wait(0.2)
	check(_birds.aloft, "and fly up at the second bell")
	await _wait(25.0)
	check(not _birds.aloft, "and come down again")
	var there := Vector2(_birds._at[0].x, _birds._at[0].z)
	var from := there + (Vector2(290, -14) - there).normalized() * 6.0
	await _stand(from)
	check(not _birds.aloft, "somebody who stands still six metres away is no bother")
	_player.velocity = Vector3(5, 0, 0)
	_birds._at[0] = _player.global_position + Vector3(2.0, 0, 0)
	await physics_frame
	await process_frame
	check(_birds.aloft, "somebody who runs is")
	await _stand(Vector2(270, -6))
	await _wait(25.0)
	_market.hours = 18.0
	await _wait(25.0)
	check(not _birds.aloft and _birds._at.all(func(at: Vector3) -> bool: return at.y > 25.0), "in the evening they sleep on the roof of the Guildhall")
	_market.hours = 6.5
	await _wait(25.0)
	check(not _birds.aloft and _birds._at.all(func(at: Vector3) -> bool: return at.y < 12.0), "and in the morning they are down again")


func _the_kite() -> void:
	await _at_time("saturday", 13.08)
	check(not _birds._pie.visible, "the kite circles")
	_market.hours = 13.09
	var low := INF
	var stole := false
	for n in 60 * 6:
		await process_frame
		low = minf(low, _birds._kite.global_position.distance_to(_market.place("stall_pies").origin))
		stole = stole or _birds._pie.visible
	check(low < 2.5 and stole, "at five past one it takes a pie (%.1f m from the stall)" % low)
	await _wait(6.0)
	check(not _birds._pie.visible, "and eats it")
