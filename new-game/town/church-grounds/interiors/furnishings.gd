class_name Furnishings
extends StaticBody3D
## The furniture and belongings in one building of the church grounds. Every piece
## can be used with the Take button: sat on, opened, lit, read, played, taken.
##
## A room is drawn as one mesh, so a house with 200 things in it costs the tablet
## a handful of draws. A piece is only drawn by itself while it moves.

const DATA := preload("res://town/church-grounds/interiors/furnishings.json")
const MODELS := preload("res://town/church-grounds/interiors/furnishings.glb")
const REACH := 2.5
## Lamps on chains and the ship in the nave, which are lit and looked at from below.
const OVERHEAD := 9.0
## How far behind the front of a big thing a small one still counts first.
const INNER := 1.1
## A room's things are drawn from this close to its edge, and cast shadows from this
## close.
const SEEN_FROM := 22.0
const SHADES_FROM := 4.0
## How far off the crosshair a small thing can be, in radians.
const CONE := 0.05
## Fire this close to a wick lights it.
const CATCHES_FROM := 0.5
## Lights that burn at once. The Compatibility renderer allows 8 on a mesh.
const LIGHTS := 3
const FLAMES := 10
const VERBS := {"sit": "Sit", "lie": "Lie down", "kneel": "Kneel", "read": "Read", "look": "Look", "take": "Take", "play": "Play", "ring": "Ring"}
## Lit when the game starts. The rest wait for someone to light them.
const LIT := ["sanctuary_lamp", "votive_stand", "altar_candle"]

static var all: Array[Furnishings] = []
static var hud: Hud

static var _parts: Dictionary[String, Mesh] = {}
static var _paint: StandardMaterial3D


class Piece:
	var id: String
	var model: String
	var facts: Dictionary
	var room: String
	## What it is, and what is written about this one.
	var title: String
	var words: String
	## In the building, and in the world.
	var where: Transform3D
	var place: Transform3D
	var box: AABB
	## Spots that somebody is using, by number.
	var taken_spots: Dictionary[int, Node] = {}
	var no_spots: Array
	var doing := ""
	var gone := false
	var lit := false
	## The moving part, while it is anywhere but at rest.
	var loose: MeshInstance3D
	var is_open := false
	var flame: Flame

	func middle() -> Vector3:
		return where * box.get_center()

	func size() -> float:
		return box.size.x * box.size.y * box.size.z

	## Where its flame is, or would be.
	func wick() -> Vector3:
		return place * Vector3(facts.wick[0], facts.wick[1], facts.wick[2])

	## What it is made of and what is special about it, and whether it burns now. A stove
	## is hot as well.
	func tags() -> Array:
		if not lit:
			return facts.tags
		return facts.tags + (["burning", "hot"] if facts.has("fire") else ["burning"])

	## No glass is round its flame, so wind puts it out.
	func is_bare() -> bool:
		return facts.tags.has("tallow") and not facts.tags.has("glass")

	## True if a spot is this near its flame, or on it if it is a stove or a grate.
	func feels(at: Vector3, near: float) -> bool:
		return wick().distance_to(at) < near or (facts.has("fire") and box.grow(0.1).has_point(place.affine_inverse() * at))


## One time in the day that somebody uses a piece.
class Visit:
	var who: String
	var title: String
	var home: String
	var doing: String
	## In minutes since midnight.
	var from: int
	var until: int
	var body: Furnishings
	var piece: Piece
	var number: int

	func place() -> Dictionary:
		return body.spot(piece, number, piece.taken_spots.get(number))

	func time() -> String:
		@warning_ignore("integer_division")
		return "%d:%02d" % [from / 60, from % 60]

	func in_a_skirt() -> bool:
		return home in ["NunsHouse", "MaidsHouse"] or who in ["housekeeper", "matron"] or who.begins_with("girl") or home == "town" and who.right(1).to_int() % 2 == 1 or who in ["older_1", "older_3"]

	## With 1 for a grown-up.
	func tall() -> float:
		return 0.72 if who.begins_with("boy") or who.begins_with("girl") else 0.86 if who.begins_with("older") else 1.0


## Everything that anybody uses on a working day.
static var _visits: Array[Visit] = []

var pieces: Array[Piece] = []
## The ones that can be lit.
var _lights: Array[Piece] = []
## Everyone who could reach something in here is inside this box.
var _around := AABB()
var _rooms: Dictionary[String, MeshInstance3D] = {}
## The ones with no roof, which are always in the sun.
var _outdoors: Array[String] = []
var _lamps: Array[OmniLight3D] = []
var _wait := 0.0


## Furnishes every building of the finished model.
static func fit(model: Node3D) -> void:
	_prepare()
	var by_building: Dictionary[String, Furnishings] = {}
	for note: Dictionary in DATA.data.things:
		if not by_building.has(note.building):
			var made := Furnishings.new()
			made.name = note.building + "Furnishings"
			by_building[note.building] = made
		by_building[note.building]._add(note)
	for made: Furnishings in by_building.values():
		model.add_child(made)
	_read_days(by_building.values())


## What the crosshair is on, in the form DoorsAndWindows.pick gives. A door is
## kept if it was already found and no piece is right under the crosshair.
static func pick(aim: Aim, door := {}) -> Dictionary:
	var best := {}
	var least := INF
	var least_size := INF
	var chest := aim.feet + Vector3.UP * 1.2
	var start := aim.eye + aim.way * maxf((chest - aim.eye).dot(aim.way), 0.0)
	for body in all:
		if not body._around.has_point(aim.feet):
			continue
		for piece in body.pieces:
			# A chain is part of the lamp that hangs on it.
			if piece.gone or piece.model == "chain":
				continue
			var place := piece.place
			if place.origin.distance_squared_to(aim.feet) > 150.0:
				continue
			var inside := place.affine_inverse()
			var struck: Variant = piece.box.grow(0.02).intersects_ray(inside * start, inside.basis * aim.way)
			var there := place * piece.box.get_center()
			var far := INF
			if struck != null:
				there = place * (struck as Vector3)
				far = start.distance_to(there)
			elif piece.box.get_longest_axis_size() < 0.5 and (there - aim.eye).angle_to(aim.way) < CONE:
				far = start.distance_to(there) - 0.25
			if piece.facts.has("flat"):
				far += 5.0
			if far == INF:
				continue
			# A loaf on a dresser is inside the dresser's box, and a jug can be past a
			# chair's back, so a much smaller thing wins over a big one just before it.
			var size := piece.size()
			var wins := far < least
			if size < least_size * 0.25:
				wins = far < least + INNER
			elif least_size < size * 0.25:
				wins = far + INNER < least
			if not wins:
				continue
			# What hangs overhead can be pointed at from across the room.
			var high := there.y - chest.y > 1.2
			if aim.away(there) > (OVERHEAD if high else REACH) or there.y - chest.y > OVERHEAD or chest.y - there.y > 2.0 or not body._is_clear(chest, there, place * piece.box.get_center()):
				continue
			least = far
			least_size = size
			best = {"body": body, "leaf": piece, "name": piece.title, "action": body._action(piece), "direct": struck != null}
	return door if door and not best.get("direct", false) else best


## The piece with this name in furnishings.json, as {body, piece}, or empty.
static func find(id: String) -> Dictionary:
	for body in all:
		for piece in body.pieces:
			if piece.id == id:
				return {"body": body, "piece": piece}
	return {}


# --- For spells ------------------------------------------------------------------------

## Every flame that a fire here would light, by where its wick is, or every one that is
## `lit`. A fire is as big as its reach, so that something as large as a ball doesn't have
## to hit the wick.
static func wicks(at: Vector3, reach: float, lit := false) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for body in all:
		if body._around.has_point(at):
			for piece in body._lights:
				if piece.lit == lit and piece.feels(at, reach):
					found.append(piece.wick())
	return found


## Every machine that a spot is on, or this near, turns once.
static func start_machines(at: Vector3, near := 0.1) -> void:
	for body in all:
		if body._around.has_point(at):
			for piece in body.pieces:
				if piece.facts.tags.has("machine") and piece.facts.has("moves") and piece.box.grow(near).has_point(piece.place.affine_inverse() * at):
					body._work(piece)


## Everything shut that this act opens flies open, within reach of a spot. Returns how many
## did.
static func fly_open(with: Dictionary, at: Vector3, reach: float) -> int:
	var count := 0
	for body in all:
		if not body._around.has_point(at):
			continue
		for piece in body.pieces:
			if piece.facts.act == "open" and not piece.is_open and Reactions.takes(with, piece.facts.tags) and (piece.place * piece.box.get_center()).distance_to(at) < reach:
				body._open(piece, true)
				count += 1
	return count


## Whatever small thing stands there to be taken comes off its table, and is loose in the
## world. It is for a wind that takes things along. Returns how many did.
static func come_loose(at: Vector3, reach: float, kilos: float) -> int:
	var count := 0
	for body in all:
		if not body._around.has_point(at):
			continue
		var rooms: Dictionary[String, bool] = {}
		for piece in body.pieces:
			var middle := piece.place * piece.box.get_center()
			if piece.gone or piece.facts.act != "take" or (piece.facts.get("kg", 1.0) as float) > kilos or middle.distance_to(at) > reach or not body._is_clear(at + Vector3.UP * 0.4, middle):
				continue
			var thing := body._as_thing(piece)
			thing.freeze = false
			piece.gone = true
			rooms[piece.room] = true
			count += 1
		for room in rooms:
			body._draw_room(room)
	return count


func _on_heated(at: Vector3) -> void:
	for piece in _lights:
		if not piece.lit and piece.feels(at, CATCHES_FROM):
			_set_alight(piece, true)


func _on_doused(at: Vector3, reach: float) -> void:
	for piece in _lights:
		if piece.lit and piece.feels(at, reach):
			_set_alight(piece, false)


func _on_blown(centre: Vector3, reach: float, wind: Vector3) -> void:
	# The middle of a gust can be past the wall of a small room, so where it comes
	# from counts as well.
	var up := Vector3.UP * 0.4
	var from := centre - wind.normalized() * reach * 0.9
	for piece in _lights:
		if piece.lit and piece.is_bare() and piece.feels(centre, reach) and (_is_clear(centre + up, piece.wick()) or _is_clear(from + up, piece.wick())):
			_set_alight(piece, false)


# --- For people who live here ----------------------------------------------------------

## Where to go to use a piece: {pose, at, facing, high, doing, number}. `at` is on
## the floor. Empty if somebody is there already.
func spot(piece: Piece, number: int, who: Node = null) -> Dictionary:
	if piece.gone or piece.no_spots.has(number) or (piece.taken_spots.get(number) not in [null, who]):
		return {}
	var note: Dictionary = piece.facts.spots[number]
	var at := piece.place * Vector3(note.at[0], 0, note.at[2])
	var way := piece.place.basis * Vector3(-sin(deg_to_rad(note.face)), 0, cos(deg_to_rad(note.face)))
	return {"pose": note.pose, "at": at, "facing": atan2(-way.x, -way.z), "high": note.at[1], "doing": piece.doing if piece.doing else note.doing, "number": number}


static func _read_days(bodies: Array) -> void:
	var by_id: Dictionary[String, Array] = {}
	for body: Furnishings in bodies:
		for piece in body.pieces:
			by_id[piece.id] = [body, piece]
	_visits.clear()
	for who: String in DATA.data.days:
		var day: Array = DATA.data.days[who].weekday
		for n in day.size():
			# Who is asleep at midnight has gone to bed before it, and is in there already.
			if not by_id.has(day[n].thing) or n == 0 and day[n].thing == day[-1].thing:
				continue
			var visit := Visit.new()
			visit.who = who
			visit.title = DATA.data.people[who].title
			visit.home = DATA.data.people[who].home
			visit.doing = day[n].doing
			visit.from = _minutes(day[n].at)
			visit.until = _minutes(day[n + 1].at) if n + 1 < day.size() else 1440
			visit.body = by_id[day[n].thing][0]
			visit.piece = by_id[day[n].thing][1]
			visit.number = int(day[n].spot)
			_visits.append(visit)


static func _minutes(time: String) -> int:
	return time.get_slice(":", 0).to_int() * 60 + time.get_slice(":", 1).to_int()


## Every time in the day that somebody uses something this near, in the same room or where
## no wall is between. Those at the nearest piece come first, in the order of the day.
static func visits(at: Vector3, reach: float) -> Array[Visit]:
	var found: Array[Visit] = []
	var room := _room_at(at)
	var away: Dictionary[String, float] = {}
	for visit in _visits:
		var key := "%s %d" % [visit.piece.id, visit.number]
		if not away.has(key):
			away[key] = INF
			if visit.body._around.has_point(at) and visit.piece.place.origin.distance_to(at) < reach + 1.5:
				var place := visit.place()
				if place and absf(place.at.y - at.y) < 1.8 and Vector2(place.at.x - at.x, place.at.z - at.z).length() < reach and (visit.body.name + visit.piece.room == room or visit.body._is_clear(at + Vector3.UP * 0.4, place.at + Vector3.UP * 1.2)):
					away[key] = snappedf(place.at.distance_to(at), 0.01)
		if away[key] < INF:
			found.append(visit)
	found.sort_custom(func(a: Visit, b: Visit) -> bool:
		var one := away["%s %d" % [a.piece.id, a.number]]
		var other := away["%s %d" % [b.piece.id, b.number]]
		return one < other or one == other and a.from < b.from)
	return found


## The house and the room of the nearest piece that no wall hides from here.
static func _room_at(at: Vector3) -> String:
	var room := ""
	var least := 6.0
	for body in all:
		if not body._around.has_point(at):
			continue
		for piece in body.pieces:
			var middle := piece.place * piece.box.get_center()
			var far := middle.distance_to(at)
			if far < least and absf(piece.place.origin.y - at.y) < 1.8 and body._is_clear(at, middle):
				least = far
				room = body.name + piece.room
	return room


## Those who are here all together when the most people are.
static func gathering(at: Vector3, reach: float) -> Array[Visit]:
	var all_day := visits(at, reach)
	var best: Array[Visit] = []
	for visit in all_day:
		var now := all_day.filter(func(other: Visit) -> bool: return other.from <= visit.from and other.until > visit.from)
		if now.size() > best.size():
			best = now
	return best


## Takes the free spot nearest to somebody, and holds it until they leave.
func claim(piece: Piece, who: Node3D, pose := "") -> Dictionary:
	var best := {}
	for number: int in piece.facts.spots.size():
		var found := spot(piece, number, who)
		if found and (pose == "" or found.pose == pose) and (best.is_empty() or found.at.distance_to(who.global_position) < best.at.distance_to(who.global_position)):
			best = found
	if best:
		piece.taken_spots[best.number] = who
	return best


func leave(piece: Piece, who: Node) -> void:
	for number: int in piece.taken_spots.keys():
		if piece.taken_spots[number] == who:
			piece.taken_spots.erase(number)


# --- Using a piece ---------------------------------------------------------------------

func use(piece: Piece, player: Player) -> bool:
	var words := piece.words
	match piece.facts.act:
		"sit", "lie", "kneel":
			var place := claim(piece, player, piece.facts.act)
			if place.is_empty():
				# A bed with no mattress can still be sat on.
				place = claim(piece, player)
			if place:
				player.rest(place, leave.bind(piece, player))
			else:
				words = "Somebody is there already."
		"open":
			_open(piece, not piece.is_open)
			if not piece.is_open:
				return true
		"light":
			_set_alight(piece, not piece.lit)
		"take":
			var thing := _as_thing(piece)
			if not Inventory.current.take(thing):
				Matter.current.remove(thing)
				hud.say("Your bag is full")
				return true
			piece.gone = true
			_draw_room(piece.room)
		_:
			if piece.facts.has("moves"):
				_work(piece)
	hud.say(piece.title, words)
	return true


func _action(piece: Piece) -> String:
	match piece.facts.act:
		"open":
			return "Close" if piece.is_open else "Open"
		"light":
			return "Put out" if piece.lit else "Light"
		"use":
			return piece.facts.get("verb", "Look")
	return VERBS[piece.facts.act]


func _set_alight(piece: Piece, on: bool) -> void:
	piece.lit = on
	_wait = 0.0
	if piece.flame and not on:
		Matter.current.puff(piece.wick() + Vector3.UP * 0.05, Color("c9ccd0"), 0.16 if piece.facts.has("fire") else 0.08)
		piece.flame.die_down()
		piece.flame = null


## Loosens the moving part from its room's mesh.
func _loosen(piece: Piece) -> MeshInstance3D:
	if piece.loose == null:
		piece.loose = MeshInstance3D.new()
		piece.loose.mesh = _parts[piece.model + "_moves"]
		piece.loose.material_override = _paint
		piece.loose.transform = piece.where * _swung(piece, 0.0)
		add_child(piece.loose)
		_draw_room(piece.room)
	return piece.loose


func _settle(piece: Piece) -> void:
	if piece.loose:
		piece.loose.queue_free()
		piece.loose = null
		_draw_room(piece.room)


func _open(piece: Piece, wide: bool) -> void:
	piece.is_open = wide
	if not piece.facts.has("moves"):
		return
	_loosen(piece)
	var swing := create_tween().set_trans(Tween.TRANS_SINE)
	swing.tween_method(_show_swing.bind(piece), 0.0 if wide else 1.0, 1.0 if wide else 0.0, 0.6)
	if not wide:
		swing.tween_callback(_settle.bind(piece))


## Turns a wheel right round, or rocks a thing and lets it come to rest.
func _work(piece: Piece) -> void:
	if piece.loose:
		return
	_loosen(piece)
	var swing := create_tween().set_trans(Tween.TRANS_SINE)
	if is_equal_approx(piece.facts.moves.get("turn", 0.0), 360.0):
		swing.tween_method(_show_swing.bind(piece), 0.0, 2.0, 2.6)
	else:
		for reach: float in [1.0, -0.6, 0.35, -0.15] if piece.facts.moves.get("turn", 90.0) < 20.0 else [1.0]:
			swing.tween_method(_show_swing.bind(piece), piece.loose.get_meta("swung", 0.0) if reach == 1.0 else -reach * 1.6, reach, 0.55)
		swing.tween_method(_show_swing.bind(piece), -0.15 if piece.facts.moves.get("turn", 90.0) < 20.0 else 1.0, 0.0, 0.6)
	swing.tween_callback(_settle.bind(piece))


func _show_swing(part: float, piece: Piece) -> void:
	if piece.loose:
		piece.loose.transform = piece.where * _swung(piece, part)


## Where the moving part is when it has gone this far.
func _swung(piece: Piece, part: float) -> Transform3D:
	var moves: Dictionary = piece.facts.moves
	var hinge := Vector3(moves.at[0], moves.at[1], moves.at[2])
	if moves.has("slide"):
		return Transform3D(Basis(), hinge + Vector3(moves.slide[0], moves.slide[1], moves.slide[2]) * part)
	var turn := deg_to_rad(moves.turn) * part
	# The models count turns round y clockwise from above, like the plans.
	var axis: Vector3 = {"x": Vector3.RIGHT, "y": Vector3.DOWN, "z": Vector3.BACK}[moves.axis]
	return Transform3D(Basis(axis, turn), hinge)


## The same thing, loose in the world, for the bag.
func _as_thing(piece: Piece) -> Thing:
	var size := piece.box.size
	var facts := {name = piece.title, about = piece.words, kg = piece.facts.kg, tags = piece.facts.tags, area = size.x * size.y,
		box = size.maxf(0.012), low = piece.box.position.y, model = "furnishing_" + piece.model, paint = _paint.albedo_texture, grip = Vector3(0, size.y * 0.5, 0)}
	if piece.box.position.y < -0.02:
		# It hung from a peg. In the hand it hangs from near its top, and put down it
		# lies flat.
		facts.grip = Vector3(0, piece.box.position.y * 0.3, 0)
		facts.limp = true
	if not ItemModels._meshes.has(facts.model):
		ItemModels._meshes[facts.model] = _parts[piece.model]
	var thing := Thing.new()
	thing.set_up("furnishing_" + piece.model, facts)
	add_child(thing)
	thing.global_transform = piece.place
	thing.home = piece.place.origin
	return thing


# --- Setting up --------------------------------------------------------------------------

static func _prepare() -> void:
	if _paint:
		return
	var scene := MODELS.instantiate()
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		_parts[String(part.name)] = part.mesh
	_paint = (_parts["chair"].surface_get_material(0) as StandardMaterial3D).duplicate()
	_paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_paint.metallic_specular = 0.1
	# Whatever comes between the camera and the detective melts away.
	_paint.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	_paint.distance_fade_min_distance = 0.5
	_paint.distance_fade_max_distance = 1.3
	scene.free()


func _init() -> void:
	collision_layer = Matter.BIG
	collision_mask = 0


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _add(note: Dictionary) -> void:
	var piece := Piece.new()
	piece.id = note.id
	piece.model = note.model
	piece.facts = DATA.data.models[note.model]
	piece.room = "%s %d %s" % [note.building, note.level, note.room]
	piece.title = piece.facts.name
	piece.words = note.get("say", piece.facts.about)
	piece.doing = note.get("doing", "")
	piece.no_spots = note.get("no_spots", [])
	piece.lit = piece.facts.act == "light" and (piece.facts.has("fire") or LIT.has(piece.model))
	var stretch := Basis.from_scale(Vector3(1, note.get("tall", 1.0), 1))
	piece.where = Transform3D(Basis(Vector3.DOWN, deg_to_rad(note.turn)) * stretch, Vector3(note.at[0], note.at[1], note.at[2]))
	piece.box = AABB(Vector3(piece.facts.low[0], piece.facts.low[1], piece.facts.low[2]), Vector3(piece.facts.size[0], piece.facts.size[1], piece.facts.size[2]))
	piece.set_meta("ground", note.has("ground"))
	pieces.append(piece)
	if piece.facts.act == "light":
		_lights.append(piece)


func _ready() -> void:
	if pieces.any(func(piece: Piece) -> bool: return piece.get_meta("ground")):
		# The ground can be felt for once the physics has started.
		await get_tree().physics_frame
		await get_tree().physics_frame
		for piece in pieces:
			var above := global_transform * piece.where.origin
			var hit := Matter.current.ray(Vector3(above.x, 60, above.z), Vector3(above.x, -5, above.z), Matter.GROUND)
			if hit:
				piece.where.origin.y = to_local(hit.position).y
			if not _outdoors.has(piece.room):
				_outdoors.append(piece.room)
	# Flames are too small to walk into, but a bolt can hit them.
	var struck := StaticBody3D.new()
	struck.collision_layer = Matter.SMALL
	struck.collision_mask = 0
	add_child(struck)
	for piece in pieces:
		piece.place = global_transform * piece.where
		_around = _around.merge(piece.place * piece.box) if _around else piece.place * piece.box
		if piece.facts.act == "light" and not piece.facts.has("fire"):
			var bulb := CollisionShape3D.new()
			bulb.shape = BoxShape3D.new()
			bulb.shape.size = Vector3.ONE * 0.26
			bulb.position = to_local(piece.wick())
			bulb.set_meta("piece", piece)
			struck.add_child(bulb)
		for solid: Array in piece.facts.solid:
			var shape := BoxShape3D.new()
			shape.size = Vector3(solid[3], solid[4], solid[5])
			var blocker := CollisionShape3D.new()
			blocker.shape = shape
			blocker.transform = piece.where * Transform3D(Basis(), Vector3(solid[0], solid[1], solid[2]))
			blocker.set_meta("piece", piece)
			add_child(blocker)
		if not _rooms.has(piece.room):
			var drawn := MeshInstance3D.new()
			drawn.material_override = _paint
			_rooms[piece.room] = drawn
			add_child(drawn)
	for room: String in _rooms:
		_draw_room(room)
		_rooms[room].visibility_range_end = SEEN_FROM + _rooms[room].get_aabb().get_longest_axis_size() / 2.0
	_around = _around.grow(12.5)
	Matter.current.heated.connect(_on_heated)
	Matter.current.doused.connect(_on_doused)
	Matter.current.blown.connect(_on_blown)
	for n in LIGHTS:
		var lamp := OmniLight3D.new()
		lamp.light_color = Flame.LIGHT
		lamp.visible = false
		_lamps.append(lamp)
		add_child(lamp)


## Joins everything in a room that is standing still into one mesh.
func _draw_room(room: String) -> void:
	var join := SurfaceTool.new()
	join.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece in pieces:
		if piece.room != room or piece.gone:
			continue
		if _parts.has(piece.model):
			join.append_from(_parts[piece.model], 0, piece.where)
		if piece.facts.has("moves") and piece.loose == null:
			join.append_from(_parts[piece.model + "_moves"], 0, piece.where * _swung(piece, 0.0))
	_rooms[room].mesh = join.commit()


# --- Fire and lamps -----------------------------------------------------------------------

## Only the nearest flames are drawn, and only the nearest few of those give light.
func _process(delta: float) -> void:
	for n in _lamps.size():
		_lamps[n].light_energy = _lamps[n].get_meta("strength", 1.0) * (1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.009 + n * 2.0) + 0.05 * sin(Time.get_ticks_msec() * 0.023 + n))
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.4
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var here := to_local(eye.global_position)
	for room: String in _rooms:
		var near := _outdoors.has(room) or _rooms[room].get_aabb().grow(SHADES_FROM).has_point(here)
		_rooms[room].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var burning: Array[Piece] = _lights.filter(func(piece: Piece) -> bool:
		# Light would shine straight through a floor, so only this storey's counts.
		var up := piece.where.origin.y - here.y
		return piece.lit and up > -2.9 and up < 5.0)
	burning.sort_custom(func(a: Piece, b: Piece) -> bool: return a.where.origin.distance_squared_to(here) < b.where.origin.distance_squared_to(here))
	for n in burning.size():
		var piece := burning[n]
		var near := n < FLAMES and piece.where.origin.distance_to(here) < 18.0
		if near and piece.flame == null:
			piece.flame = Flame.new()
			piece.flame.shines = false
			piece.flame.tall = 0.2 if piece.facts.has("fire") else 0.06
			add_child(piece.flame)
			piece.flame.global_position = piece.wick()
			piece.flame.flare(0.3)
		elif not near and piece.flame:
			piece.flame.queue_free()
			piece.flame = null
	for n in _lamps.size():
		var on := n < burning.size() and burning[n].flame != null
		_lamps[n].visible = on
		if on:
			var fire := burning[n].facts.has("fire")
			_lamps[n].global_position = burning[n].wick() + burning[n].place.basis * (Vector3(0, 0.15, 0.3) if fire else Vector3(0, 0.1, 0))
			_lamps[n].omni_range = 6.5 if fire else 4.5
			_lamps[n].set_meta("strength", 1.5 if fire else 0.9)


## True if no wall stands between the chest and a spot on a piece. What hangs on a wall,
## or is sunk into it a little, still counts, but not from the other side of that wall.
func _is_clear(chest: Vector3, spot_there: Vector3, middle := spot_there) -> bool:
	var hit := Matter.current.ray(chest, spot_there, Matter.GROUND)
	return hit.is_empty() or (hit.position.distance_to(spot_there) < 0.35 and (middle - hit.position).dot(hit.normal) > -0.05)
