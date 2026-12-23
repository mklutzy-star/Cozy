class_name MarketDay
extends Node3D
## The market on the square: 23 stalls, the stone cross, the glove on its pole, carts,
## flags and birds. The hour and the day decide what is there, as the routine says.
##
## A row of stalls is drawn as two meshes, so the whole market costs the tablet about
## thirty draws: one that casts shadows, and one with the goods, which lie in the shade
## of the awnings anyway.

const DATA := preload("res://market/day/market_day.json")
const PARTS := preload("res://market/day/market_day.glb")
const FLAGS := preload("res://market/day/flags.gdshader")
## Goods are drawn from this close to their row, in metres.
const GOODS_SEEN_FROM := 60.0
## A post or an awning this close to the camera melts away.
const MELTS_FROM := 1.2
## Nothing is put up on top of the player: a thing waits until they are this far from it.
const ROOM := 0.5

@export var island: Island
@export var player: Player
## The time of day and the day, until the game has its own. Saturday is market day.
@export_range(0.0, 24.0, 0.01) var hours := 11.0: set = _set_hours
@export_enum("weekday", "saturday", "sunday") var day := "saturday": set = _set_day

## Each part of the model, by its name such as stall_bread-goods.
var _meshes: Dictionary[String, Mesh] = {}
## Which parts each drawn mesh is made of now, by its name such as west-goods.
var _shown: Dictionary[String, PackedStringArray] = {}
var _drawn: Dictionary[String, MeshInstance3D] = {}
## The shapes that stop people, blades and arrows, by the part that they belong to.
var _shapes: Dictionary[String, Array] = {}
## The parts that are out now, and whether something still waits for the player to step aside.
var _out: Dictionary[String, bool] = {}
var _waits := false
## Nothing changes between these hours, so that a clock that runs costs nothing.
var _from := 0.0
var _until := 0.0
var _paint: StandardMaterial3D
## The same, for posts and awnings, which melt away right in front of the camera.
var _frame_paint: StandardMaterial3D
var _shine: StandardMaterial3D


func _ready() -> void:
	var model := PARTS.instantiate()
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(part.name)] = part.mesh
	_paint = (_meshes.values()[0] as Mesh).surface_get_material(0)
	_frame_paint = _paint.duplicate()
	_frame_paint.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	_frame_paint.distance_fade_min_distance = 0.4
	_frame_paint.distance_fade_max_distance = MELTS_FROM
	_shine = _paint.duplicate()
	_shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	model.free()
	for id: String in DATA.data.places:
		_make_solid(id)
	refresh()


func _physics_process(_delta: float) -> void:
	if _waits and Engine.get_physics_frames() % 15 == 0:
		refresh()


## Where a thing of the market stands, with its front towards +Z.
func place(id: String) -> Transform3D:
	var about: Dictionary = DATA.data.places[id]
	var at := Vector3(about.at[0], island.height_at(about.at[0], about.at[1]), about.at[1])
	return Transform3D(Basis(Vector3.UP, deg_to_rad(about.turn)), at)


## Where someone stands who uses it, looking along -Z. The numbers are those in the routine.
## A spot has across, along and which way to look, and on the cross also how high.
func spot(id: String, number: int) -> Transform3D:
	var about: Array = DATA.data.places[id].spots[number]
	var at := place(id) * Vector3(about[0], 0.0, about[1])
	at.y = island.height_at(at.x, at.z)
	if about.size() > 3: # Up on the steps of the cross.
		at.y = place(id).origin.y + about[3]
	return Transform3D(Basis(Vector3.UP, deg_to_rad(DATA.data.places[id].turn + about[2])), at)


## True while a part belongs there, at the hour and on the day that it is now.
func is_out(part: String) -> bool:
	var about: Dictionary = DATA.data.parts[part]
	# A shop sign, or a line of flags, waits until the house that it hangs from is there.
	var house: String = DATA.data.places[about.place].get("needs", "")
	if house and not island.get_parent().has_node(house):
		return false
	var when: Dictionary = about.get("when", {})
	if when.is_empty():
		return true
	for span: Array in when.get(day, []):
		if hours >= span[0] and hours < span[1]:
			return true
	return false


## Puts out what belongs to this hour and takes in the rest. Only a row where something
## has changed is drawn again.
func refresh() -> void:
	if _meshes.is_empty():
		return
	var parts: Dictionary = DATA.data.parts
	_from = 0.0
	_until = 24.0
	for part: String in parts:
		for span: Array in parts[part].get("when", {}).get(day, []):
			for edge: float in span:
				if edge <= hours:
					_from = maxf(_from, edge)
				else:
					_until = minf(_until, edge)
	var comes: Array = parts.keys().filter(func(part: String) -> bool: return not _out.get(part, false) and is_out(part))
	var taken: Dictionary[String, bool] = {} # Places where the player stands in the way.
	for part: String in comes:
		if _is_in_the_way(part):
			taken[parts[part].place] = true
	_waits = not taken.is_empty()
	var wanted: Dictionary[String, PackedStringArray] = {}
	for part: String in parts:
		var out := is_out(part) and not (part in comes and taken.has(parts[part].place))
		var drawn: String = parts[part].drawn
		if not wanted.has(drawn):
			wanted[drawn] = PackedStringArray()
		if out:
			wanted[drawn].append(part)
		if out != _out.get(part, true):
			for shape: CollisionShape3D in _shapes[part]:
				shape.set_deferred("disabled", not out)
			if not out and _shapes[part]:
				_take_arrows((_shapes[part][0] as Node).get_parent())
		_out[part] = out
	for drawn in wanted:
		if _shown.get(drawn) != wanted[drawn]:
			_shown[drawn] = wanted[drawn]
			_draw(drawn)


## Arrows that stick in a thing go with it, or they would hang in the air.
func _take_arrows(body: Node) -> void:
	for child in body.get_children():
		if not child is CollisionShape3D:
			child.queue_free()


## Whether the player stands where this part would stop them.
func _is_in_the_way(part: String) -> bool:
	for shape: CollisionShape3D in _shapes[part]:
		var around: AABB = shape.get_meta("around")
		for high: float in [0.2, 0.8, 1.4]:
			if around.has_point(shape.global_transform.affine_inverse() * (player.global_position + Vector3.UP * high)):
				return true
	return false


func _set_hours(to: float) -> void:
	hours = fposmod(to, 24.0)
	if hours < _from or hours >= _until:
		refresh()


func _set_day(to: String) -> void:
	day = to
	refresh()


func _draw(drawn: String) -> void:
	if not _drawn.has(drawn):
		var mesh := MeshInstance3D.new()
		mesh.name = drawn.to_pascal_case()
		add_child(mesh)
		_drawn[drawn] = mesh
	var join := SurfaceTool.new()
	join.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in _shown[drawn]:
		join.append_from(_meshes[part], 0, place(DATA.data.parts[part].place))
	var made := _drawn[drawn]
	made.mesh = join.commit() if _shown[drawn] else null
	made.material_override = _shine if drawn.ends_with("glow") else _frame_paint if drawn.ends_with("frames") else _paint
	if drawn.ends_with("flags"):
		var cloth := ShaderMaterial.new()
		cloth.shader = FLAGS
		cloth.set_shader_parameter("picture", _paint.albedo_texture)
		made.material_override = cloth
	elif drawn.ends_with("goods") or drawn.ends_with("glow"):
		made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.visibility_range_end = GOODS_SEEN_FROM + made.get_aabb().get_longest_axis_size() / 2.0


## One body for each thing, with a shape for each piece of it that says what it is made of.
func _make_solid(id: String) -> void:
	var body := StaticBody3D.new()
	body.name = id.to_pascal_case()
	body.collision_layer = Matter.BIG
	body.transform = place(id)
	for part: String in DATA.data.parts:
		if DATA.data.parts[part].place != id:
			continue
		# The cross is stone, like a house, and the camera keeps clear of it as of a wall.
		if DATA.data.parts[part].tags[0] == "stone":
			body.collision_layer = Matter.GROUND
		var made: Array[CollisionShape3D] = []
		for piece: Dictionary in DATA.data.parts[part].get("solid", []):
			var shape := CollisionShape3D.new()
			var around: AABB
			if piece.has("points"):
				var hull := ConvexPolygonShape3D.new()
				hull.points = PackedVector3Array(piece.points.map(func(p: Array) -> Vector3: return Vector3(p[0], p[1], p[2])))
				shape.shape = hull
				around = AABB(hull.points[0], Vector3.ZERO)
				for corner in hull.points:
					around = around.expand(corner)
			else:
				var box := BoxShape3D.new()
				box.size = Vector3(piece.size[0], piece.size[1], piece.size[2])
				shape.shape = box
				around = AABB(-box.size / 2.0, box.size)
				shape.position = Vector3(piece.at[0], piece.at[1], piece.at[2])
				shape.rotation = Vector3(deg_to_rad(piece.get("tilt", 0.0)), deg_to_rad(piece.get("turn", 0.0)), 0.0)
			shape.set_meta("tags", piece.tags)
			shape.set_meta("around", around.grow(ROOM))
			body.add_child(shape)
			made.append(shape)
		_shapes[part] = made
	add_child(body)
