class_name Growth
extends Node3D
## What Quicken makes grow. What is there decides what comes up: meadow flowers
## from soil, fireweed from ash, ferns and moss from paving, a trailing plant up a
## wall, lilies on water. Wood that was cut long ago puts out blossom again.

## Cells of plants.png.
enum {GRASS, DAISY, BLUEBELL, FOXGLOVE, FIREWEED, FERN, PARSLEY, THRIFT, TRAIL, BEAN_LEAF, BEAN_FLOWER, PAD, LILY, MUSHROOM, PODS, TENDRIL, STEM, MOSS, YELLOW_WING, RED_WING, BLUE_WING, TWIG, SNOWDROP, PETALS, WHEAT, LEEK, REED, BEACH_GRASS, DAFFODIL, CABBAGE = 32, CROCUS, HOLLY}

## For each kind of ground: [plant, how many, how tall in metres].
const MEADOWS := [
	[[GRASS, 26, 0.6], [DAISY, 30, 0.62], [PARSLEY, 11, 1.0], [FERN, 9, 0.5]],
	[[GRASS, 20, 0.5], [BLUEBELL, 42, 0.52], [FERN, 7, 0.66]],
	[[GRASS, 22, 0.6], [FOXGLOVE, 15, 1.25], [DAISY, 16, 0.52], [FERN, 14, 0.55]],
]
const AFTER_FIRE := [[GRASS, 20, 0.6], [FIREWEED, 32, 1.2], [DAISY, 6, 0.5]]
const SHORE := [[GRASS, 20, 0.4], [THRIFT, 38, 0.36]]
const PAVING := [[FERN, 15, 0.5], [THRIFT, 12, 0.32], [BLUEBELL, 5, 0.4]]
const WALL := [[TRAIL, 40, 0.6], [FERN, 7, 0.45], [THRIFT, 8, 0.32]]
const TIMBER := [[MUSHROOM, 12, 0.2], [TRAIL, 4, 0.3], [FERN, 3, 0.3]]
const POOL := [[PAD, 17, 0.72], [LILY, 8, 0.42]]
const COLD := [[SNOWDROP, 46, 0.44]]
const NIGHT := [[GRASS, 20, 0.5], [BLUEBELL, 26, 0.56], [SNOWDROP, 18, 0.42], [MUSHROOM, 12, 0.3]]
## And on a loose thing, where the heights are shares of its size.
const ON_WOOD := [[TWIG, 22, 0.5]]
const ON_SCRAP := [[DAISY, 5, 0.6], [GRASS, 5, 0.6]]
const ON_REST := [[TRAIL, 10, 0.55], [FERN, 5, 0.5], [THRIFT, 4, 0.45]]
const MOST := 14
## How fast it runs outwards, in metres a second.
const RUNS := 2.4
## Seconds before fire in one patch reaches the next.
const FIRE_SPREADS := 0.9
const FROST_STAYS := 24.0
## Seconds that it stays when it has no roots.
const STAYS := 60.0
## These many plants are for a patch that reaches this far.
const FULL := 1.7
## And no patch reaches further than this.
const WIDEST := 3.4
const NIGHT_LIGHT := Color("a9b8ff")
## Rows of crops stand this far apart, in heaped soil of this height and this width, and in a
## row each kind needs so much room, in metres. The first of a row comes up first.
const ROWS_APART := 0.72
const HEAPED := Vector2(0.27, 0.085)
const NEEDS := {WHEAT: 0.17, LEEK: 0.24, CABBAGE: 0.42}

static var _all: Array[Growth] = []
static var _cards: Array[ArrayMesh] = []
## The moment in which the last of them comes up, of all that are waiting.
static var _last_turn := -1

## The tags of what it grows on, or of the thing that it grows out of.
var tags: Array = ["soil"]
var normal := Vector3.UP
var reach := 1.0
var player: Player
## The loose thing it grows out of, if it isn't on the ground.
var host: Thing
## The place was burnt, or wet, when it was cast.
var ash := false
var lush := false
var open_water := false
## Seconds until it dies back. INF for what has taken root.
var stays := INF
## All of it opens in one moment.
var at_once := false
## And a little later it has flowered, and sheds its seed.
var goes_to_seed := false
## Its flowers glow.
var by_night := false
## Stopped as they are, under snow, until something warm comes to them.
var asleep := false
## Its roots hold the wall that it grows on.
var holds_wall := false
## What a spell has said that comes up, as [plant, how many, how tall], and nothing else does.
var own: Array = []
## Those of `own` stand in so many rows that go this way, one kind to a row. Each plant comes
## up so many seconds after the one before it.
var rows := 0
var along := Vector3.FORWARD
var each := 0.1
## How many times as big all of it is, in good soil.
var bigger := 1.0
var has_butterflies := true
## Moss creeps out over the ground, or the wall, that they stand on.
var is_mossy := false
## They shine in this colour, and light up what is this near, in metres.
var glows := Color.TRANSPARENT
var shines_on := 2.5

var _skin := ShaderMaterial.new()
var _moss: ShaderMaterial
var _soil := ShaderMaterial.new()
var _sprouts_at := 0
var _is_up := false
var _now := 0.0
## How much frost is on the plants, from 1 down to 0.
var _frost := 0.0
var _size := 1.0
var _wither := 0.0
var _gust := Vector3.ZERO
var _going := false
## Where its plants stand.
var _roots: Array[Vector3] = []
var _tops := PackedVector3Array()
var _dies_at := INF
var _has_flowered := false
var _since_brushed := 0.0
## The wind can take petals off it again from then on.
var _full_again := 1.2


static func skin() -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = load("res://magic/plant.gdshader")
	made.set_shader_parameter("plants", load("res://magic/plants.png"))
	return made


## The one growing here, or out of this thing, if there is one.
static func at_spot(at: Vector3, on: Thing = null) -> Growth:
	for growth in _all:
		if growth.host == on and (on or growth.global_position.distance_to(at) < growth.reach * 0.7):
			return growth
	return null


## All that grow on the ground within reach of a spot.
static func around(at: Vector3, near: float) -> Array[Growth]:
	return _all.filter(func(growth: Growth) -> bool: return growth.host == null and growth.global_position.distance_to(at) < growth.reach + near)


## Where the tops of its plants are, and halfway up to them.
func tips() -> PackedVector3Array:
	var places := PackedVector3Array()
	for place in _tops:
		places.append(place)
		places.append(global_position + (place - global_position) * randf_range(0.5, 0.9))
	return places


## Everything that grows round here dies back.
static func clear(at: Vector3, near: float) -> void:
	for growth: Growth in _all.duplicate():
		if growth.host == null and growth.global_position.distance_to(at) < near:
			growth.die_back(1.2)


func _ready() -> void:
	_all.append(self)
	if _all.size() > MOST:
		_all[0].die_back()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_skin = skin()
	_dies_at = stays
	# To find a place for every plant is a lot of work, so in one moment only one patch comes up.
	_sprouts_at = maxi(Engine.get_physics_frames(), _last_turn + 1)
	_last_turn = _sprouts_at
	if _sprouts_at == Engine.get_physics_frames():
		_sprout()


func _sprout() -> void:
	_is_up = true
	var many := clampf(pow(reach / FULL, 2.0), 0.3, 3.0) if host == null and own.is_empty() else 1.0
	var places: Array[Transform3D] = []
	var customs: Array[Color] = []
	if rows > 0:
		_plant_in_rows(places, customs)
	for kind: Array in _what_grows() if rows == 0 else []:
		for n: int in ceili(int(kind[1]) * many):
			if host:
				_place_on_host(kind[0], float(kind[2]) * reach, places, customs)
			else:
				_place(kind[0], float(kind[2]), places, customs)
	for place in places:
		_roots.append(place.origin)
		_tops.append(place.origin + place.basis.y * 0.85)
	# Those that lie flat are one card each, and the rest are two crossed.
	for crossed: bool in [true, false]:
		var some := range(places.size()).filter(func(n: int) -> bool: return (customs[n].b < 0.5) == crossed)
		if some:
			var part := cards(some.map(func(n: int) -> Transform3D: return places[n]), some.map(func(n: int) -> Color: return customs[n]), _skin, crossed)
			part.top_level = host == null
			add_child(part)
	if host == null and (is_mossy or _ground() == "paving" and own.is_empty()):
		_add_moss()
	if by_night:
		_skin.set_shader_parameter("glow", 1.0)
		var glow := Glow.new(NIGHT_LIGHT, 0.8, 2.5 + reach)
		glow.position = normal * 0.6
		add_child(glow)
	if glows.a > 0.0:
		_shine()
	Matter.current.heated.connect(_on_heated)
	Matter.current.doused.connect(_on_doused)
	Matter.current.blown.connect(_on_blown)
	if has_butterflies and host == null and _ground() == "meadow" and normal.y > 0.7 and not Frost.slippery(global_position):
		for n in 2 + int(lush or ash):
			var butterfly := Butterfly.new()
			butterfly.garden = self
			butterfly.player = player
			butterfly.wing = [YELLOW_WING, RED_WING, BLUE_WING].pick_random()
			for place in places:
				butterfly.perches.append(place.origin + place.basis.y * 0.94)
			add_child(butterfly)


func _exit_tree() -> void:
	_all.erase(self)


## They light up one after the other, as they have come up, and small lights go up between them.
func _shine() -> void:
	_skin.set_shader_parameter("glow_tone", Vector3(glows.r, glows.g, glows.b))
	_skin.set_shader_parameter("glow", 0.0)
	var glow := Glow.new(glows, 0.0, shines_on)
	glow.position = normal * 0.9
	add_child(glow)
	var lights := Flecks.lasting("living lights", global_position, maxf(reach, 0.75))
	add_child(lights)
	var up := create_tween()
	up.tween_interval(0.35)
	up.tween_method(func(share: float) -> void:
		_skin.set_shader_parameter("glow", share)
		glow.energy = 1.3 * share
		glow.reach = shines_on, 0.0, 1.0, 0.9)


## Hail has come down on it. It lies flat, and its petals are off.
func beat_down() -> void:
	if _going or asleep:
		return
	_shed(16)
	create_tween().tween_property(self, "_size", maxf(_size * 0.6, 0.4), 0.4)


## A door opens where it grows. The plants that stood in this box are gone, and so is the
## moss there. `place` is where the box is seen from.
func make_way(place: Transform3D, box: AABB) -> void:
	var into := place.affine_inverse()
	for part in get_children():
		if part is MultiMeshInstance3D:
			var many := (part as MultiMeshInstance3D).multimesh
			for n in many.instance_count:
				var root := (part as MultiMeshInstance3D).global_transform * many.get_instance_transform(n).origin
				if box.has_point(into * root):
					many.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), root))
		elif part is MeshInstance3D and (part as MeshInstance3D).material_override == _moss:
			(part as MeshInstance3D).mesh = await WallHole.cut_out((part as MeshInstance3D).mesh, into * (part as MeshInstance3D).global_transform, box)
	_roots = _roots.filter(func(root: Vector3) -> bool: return not box.has_point(into * root))


## More of the same, bigger.
func refresh() -> void:
	_wither = 0.0
	_dies_at = maxf(_dies_at, _now + stays)
	create_tween().tween_property(self, "_size", minf(_size + 0.3, 1.7), 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shed(12)


## The plants stop as they are, and turn white all over. They live, and nothing takes them
## any more until it gets warm.
func sleep() -> void:
	asleep = true
	_dies_at = INF
	create_tween().tween_property(self, "_frost", 1.0, 0.6)


func wake() -> void:
	asleep = false
	_frost = minf(_frost, 0.6)
	_dies_at = _now + stays


func die_back(seconds := 3.0) -> void:
	if _going:
		return
	_going = true
	_all.erase(self)
	var fade := create_tween()
	fade.tween_property(self, "_wither", 1.0, seconds * 0.6)
	fade.tween_property(self, "_size", 0.0, seconds * 0.4)
	fade.tween_callback(queue_free)


## What it counts as. Crops can be eaten.
func grown_tags() -> Array:
	return Reactions.tags("crops") if rows > 0 else ["plant"]


func _what_grows() -> Array:
	if own:
		return own
	if host:
		match Tags.mostly(tags):
			"wood":
				return ON_WOOD
			"paper", "plant", "cloth", "straw", "feather":
				return ON_SCRAP
		return ON_REST
	if open_water:
		return POOL
	if Frost.slippery(global_position) or tags.has("ice") or tags.has("frozen"):
		return COLD
	if normal.y < 0.5:
		return WALL
	match _ground():
		"timber":
			return TIMBER
		"paving":
			return PAVING
	if by_night:
		return NIGHT
	if ash:
		return AFTER_FIRE
	return SHORE if by_the_sea() else MEADOWS.pick_random()


## What it finds under it, by what that mostly is. Moss and ferns come up on anything hard.
func _ground() -> String:
	match Tags.mostly(tags):
		"soil", "water", "plant":
			return "meadow"
		"wood", "cloth", "leather", "paper":
			return "timber"
	return "paving"


func by_the_sea() -> bool:
	return global_position.y < 1.7


## Finds a spot for one plant, near the middle more often than not.
func _place(cell: int, tall: float, places: Array[Transform3D], customs: Array[Color]) -> void:
	var lie := Shapes.upright_on(normal)
	for attempt in 6:
		var far := pow(randf(), 0.55)
		var out := Vector2.from_angle(randf() * TAU) * reach * far
		var on := lie * Vector3(out.x, 0, out.y)
		if normal.y < 0.5:
			# Up the wall more than across it.
			var side := normal.cross(Vector3.UP).normalized()
			on = side * out.x * 0.75 + Vector3.UP * (absf(out.y) * 1.9 - 0.25)
		var at := global_position + on
		if open_water:
			if absf(Matter.current.water_top(at) - global_position.y) > 0.01:
				continue
			if cell == PAD and places.any(func(other: Transform3D) -> bool: return other.origin.distance_to(at) < tall * 0.72):
				continue
			at.y += 0.02
		else:
			var hit := Matter.current.ray(at + normal * 0.7, at - normal * 0.7, Matter.GROUND | Matter.BIG)
			if hit.is_empty() or hit.normal.dot(normal) < 0.4:
				continue
			at = hit.position - hit.normal * 0.01
		# Tallest in the middle.
		var size := tall * bigger * randf_range(0.75, 1.2) * (1.15 - 0.4 * far) * (1.25 if lush else 1.0)
		var turn := Basis(Vector3.UP, randf() * TAU)
		var lies := 0.0
		if cell == PAD:
			turn = turn * Basis(Vector3.RIGHT, -PI / 2.0)
			lies = 1.0
		elif cell == LILY:
			at += Vector3.UP * 0.015
		elif normal.y < 0.5:
			var flat := Basis(normal.cross(Vector3.UP).normalized() * -1.0, Vector3.UP, normal)
			if cell == TRAIL:
				turn = flat * Basis(Vector3.BACK, randf_range(-0.7, 0.7)) * Basis(Vector3.RIGHT, 0.12)
				at += normal * 0.02 - Vector3.UP * size * 0.4
				lies = 0.7
			else:
				turn = flat * Basis(Vector3.RIGHT, 0.55)
		var wide := size * shape_of(cell)
		places.append(Transform3D(turn.scaled_local(Vector3(wide, size, wide)), at))
		customs.append(Color(cell, (0.0 if at_once else on.length() / RUNS) + randf() * 0.15, lies, randf()))
		return


## How wide a cell of the sheet is for its height.
static func shape_of(cell: int) -> float:
	return 0.5 if cell < TRAIL or cell >= WHEAT and cell < CABBAGE else 1.0


## Each in its place, on soil that is heaped up along the rows.
func _plant_in_rows(places: Array[Transform3D], customs: Array[Color]) -> void:
	var side := along.cross(Vector3.UP).normalized()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for row in rows:
		var kind: Array = own[row % own.size()]
		var middle := global_position + side * (row - (rows - 1) * 0.5) * ROWS_APART * sqrt(bigger)
		_heap_up(tool, middle, side)
		var apart := (NEEDS[kind[0]] as float) * sqrt(bigger)
		var many := maxi(roundi(reach * 2.0 / apart), 1)
		for n in many:
			var at := middle + along * (n - (many - 1) * 0.5) * apart + side * randf_range(-0.03, 0.03)
			var hit := Matter.current.ray(at + Vector3.UP * 0.7, at + Vector3.DOWN * 0.7, Matter.GROUND | Matter.BIG)
			if hit.is_empty():
				continue
			var size := (kind[2] as float) * bigger * randf_range(0.88, 1.12)
			var turn := Basis(Vector3.UP, randf() * TAU)
			places.append(Transform3D(turn.scaled_local(Vector3(size * shape_of(kind[0]), size, size * shape_of(kind[0]))), hit.position + Vector3.UP * HEAPED.y * 0.7))
			customs.append(Color(kind[0], (n * apart / (NEEDS[LEEK] as float)) * each + 0.12 + randf() * 0.08, 0.0, randf()))
	tool.generate_normals()
	var soil := MeshInstance3D.new()
	soil.mesh = tool.commit()
	_soil.shader = load("res://magic/tilled.gdshader")
	_soil.set_shader_parameter("seed", randf() * 40.0)
	soil.material_override = _soil
	soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(soil)


## One row of heaped soil, which lies on the ground as that goes up and down. UV is in metres,
## and UV2 says how far up the heap a corner is, and how far along the row.
func _heap_up(tool: SurfaceTool, middle: Vector3, side: Vector3) -> void:
	var steps := maxi(roundi(reach * 2.0 / 0.16), 2)
	var before: Array[Vector3] = []
	for n in steps + 1:
		var here := middle + along * ((float(n) / steps) * 2.0 - 1.0) * (reach + 0.12)
		# It thins out at both ends.
		var full := clampf(minf(n, steps - n) * 0.5, 0.0, 1.0)
		var row: Array[Vector3] = []
		for across: Vector2 in [Vector2(-1.0, -0.2), Vector2(-0.5, 0.72), Vector2(0.0, 1.0), Vector2(0.5, 0.72), Vector2(1.0, -0.2)]:
			var at := here + side * across.x * HEAPED.x * (0.55 + 0.45 * full) * randf_range(0.88, 1.12)
			var hit := Matter.current.ray(at + Vector3.UP * 0.7, at + Vector3.DOWN * 0.7, Matter.GROUND | Matter.BIG)
			var ground: float = hit.position.y if hit else at.y
			row.append(Vector3(at.x, ground + across.y * HEAPED.y * full * randf_range(0.8, 1.2), at.z) - global_position)
		if before:
			for k in 4:
				for corner: Array in [[before[k], k], [row[k], k], [before[k + 1], k + 1], [row[k], k], [row[k + 1], k + 1], [before[k + 1], k + 1]]:
					var at: Vector3 = corner[0]
					tool.set_uv(Vector2(at.x, at.z))
					tool.set_uv2(Vector2(1.0 - absf((corner[1] as int) - 2.0) * 0.5, float(n) / steps))
					tool.add_vertex(at)
		before = row


## Finds a spot for one plant on the thing it grows from, pointing out of it.
func _place_on_host(cell: int, tall: float, places: Array[Transform3D], customs: Array[Color]) -> void:
	var faces := host.mesh.mesh.get_faces()
	var best := Vector3.ZERO
	var out := Vector3.UP
	var least := INF
	for attempt in 5:
		@warning_ignore("integer_division")
		var k := (randi() % (faces.size() / 3)) * 3
		var at := (faces[k] + faces[k + 1] + faces[k + 2]) / 3.0
		var crowded := 0.0
		for other in places:
			crowded += 1.0 / (0.02 + other.origin.distance_to(at))
		if crowded < least:
			least = crowded
			best = at
			out = (faces[k + 2] - faces[k]).cross(faces[k + 1] - faces[k]).normalized()
	# It leans out of the face it grows from, but reaches for the light.
	var up := (out * 0.9 + Vector3.UP * 0.8 + Vector3(randf(), randf(), randf()) * 0.3).normalized()
	var size := tall * randf_range(0.7, 1.25) * (1.3 if lush else 1.0)
	var wide := size * shape_of(cell)
	var turn := Shapes.upright_on(up) * Basis(Vector3.UP, randf() * TAU)
	places.append(Transform3D(turn.scaled_local(Vector3(wide, size, wide)), best))
	customs.append(Color(cell, randf() * (0.1 if at_once else 0.7), 0.0, randf()))


## A painted card for each place, or two that cross.
static func cards(places: Array, customs: Array, paint: Material, crossed := true) -> MultiMeshInstance3D:
	if _cards.is_empty():
		for both in 2:
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			for turn in both + 1:
				for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
					tool.set_normal(Vector3.UP)
					tool.set_uv(Vector2(corner.x, 1.0 - corner.y))
					tool.add_vertex(Vector3(0, corner.y, corner.x - 0.5) if turn else Vector3(corner.x - 0.5, corner.y, 0))
			_cards.append(tool.commit())
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _cards[1 if crossed else 0]
	many.instance_count = places.size()
	for n in places.size():
		many.set_instance_transform(n, places[n])
		many.set_instance_custom_data(n, customs[n])
	var part := MultiMeshInstance3D.new()
	part.multimesh = many
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


func _add_moss() -> void:
	_moss = ShaderMaterial.new()
	_moss.shader = load("res://magic/moss.gdshader")
	_moss.set_shader_parameter("plants", load("res://magic/plants.png"))
	_moss.set_shader_parameter("seed", randf() * 40.0)
	var sheet := MeshInstance3D.new()
	sheet.mesh = Shapes.drape(global_position, normal, reach * 1.15, 10, Matter.current.loose_near(global_position, reach * 1.6))
	sheet.material_override = _moss
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)


# --- What happens to it ---------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if Matter.current.paused or _sprouts_at > Engine.get_physics_frames():
		return
	if not _is_up and not _going:
		_sprout()
	_now += delta
	_since_brushed += delta
	if _now > _dies_at:
		die_back()
	if goes_to_seed and not _has_flowered and _now > 2.4:
		_run_to_seed()
	_gust = _gust.move_toward(Vector3.ZERO, delta * 1.6)
	_skin.set_shader_parameter("now", _now)
	_skin.set_shader_parameter("size", _size)
	_skin.set_shader_parameter("wither", _wither)
	_skin.set_shader_parameter("gust", _gust)
	_skin.set_shader_parameter("feet", player.global_position if host == null else Vector3.DOWN * 1000.0)
	if asleep:
		_skin.set_shader_parameter("frost", _frost)
		_since_brushed = 0.0
		if Matter.current.warmth_at(global_position) > 0.3:
			wake()
	elif _frost > 0.0:
		_frost -= delta / FROST_STAYS * (1.0 + Matter.FIRE_THAWS * Matter.current.warmth_at(global_position))
		_skin.set_shader_parameter("frost", maxf(_frost, 0.0))
	if rows > 0:
		_soil.set_shader_parameter("grown", clampf(_now / 0.8, 0.0, 1.0) * minf(_size, 1.0))
	if _moss:
		_moss.set_shader_parameter("grown", clampf(_now / 1.1, 0.0, 1.0) * minf(_size, 1.0))
		_moss.set_shader_parameter("wither", _wither)
	# Walking through it, or shoving what it grows on, knocks a few petals loose.
	if _since_brushed < 0.5 or _now < 1.2:
		return
	if host == null and player.velocity.length() > 1.0 and player.global_position.distance_to(global_position) < reach:
		_since_brushed = 0.0
		_shed(4, player.global_position + Vector3.UP * 0.25)
	elif host and host.is_inside_tree() and host.linear_velocity.length() > 0.7 or _since_brushed > 4.0 and Tags.mostly(tags) == "wood":
		_since_brushed = 0.0
		_shed(3)


func _shed(count: int, from := Vector3.INF) -> void:
	var near := from != Vector3.INF
	Matter.current.add_child(petals(from if near else global_position + normal * (0.0 if host else 0.3), count, 0.25 if near else reach * 0.6))


## A whole summer in a few seconds: the petals fall, the seed flies, and it turns to gold.
func _run_to_seed() -> void:
	_has_flowered = true
	_shed(36)
	var ripen := create_tween()
	ripen.tween_property(self, "_wither", 0.5, 2.2)
	ripen.tween_callback(func() -> void: Matter.current.add_child(petals(global_position + normal * 0.4, 18, reach * 0.6, PODS, 1.5)))


## Petals that flutter down, or leaves thrown up.
static func petals(at: Vector3, count: int, wide: float, cell := PETALS, rise := 0.9) -> CPUParticles3D:
	var bits := Shapes.burst(at, Color.WHITE, count, wide, rise, 1.9, 1.3, 1.1)
	var paint := ShaderMaterial.new()
	paint.shader = load("res://magic/petal.gdshader")
	paint.set_shader_parameter("plants", load("res://magic/plants.png"))
	paint.set_shader_parameter("cell", float(cell))
	bits.mesh = QuadMesh.new()
	bits.material_override = paint
	bits.scale_amount_min = 0.06 if cell == PETALS else 0.12
	bits.scale_amount_max = 0.11 if cell == PETALS else 0.2
	bits.particle_flag_rotate_y = true
	bits.angular_velocity_min = -260.0
	bits.angular_velocity_max = 260.0
	bits.tangential_accel_min = -1.0
	bits.tangential_accel_max = 1.0
	bits.damping_min = 0.3
	bits.damping_max = 0.8
	return bits


## It dries, goes black and crumbles, and sets fire to the flowers beside it.
func _on_heated(at: Vector3) -> void:
	if _going or open_water or not is_inside_tree() or at.distance_to(global_position) > reach + 0.3:
		return
	if asleep:
		# The snow on them goes first.
		wake()
		return
	_going = true
	_all.erase(self)
	var burn := create_tween()
	burn.tween_method(func(share: float) -> void: _skin.set_shader_parameter("burnt", share), 0.0, 1.0, 1.4)
	burn.parallel().tween_property(self, "_wither", 1.0, 0.8)
	burn.tween_property(self, "_size", 0.0, 1.0)
	burn.tween_callback(queue_free)
	var from := global_position
	var sparks := Shapes.sparks(from + normal * 0.3, Color("ffb14e"), 30, 1.8, 1.3, 0.04, -0.8)
	sparks.emission_sphere_radius = reach * 0.6
	Matter.current.add_child(sparks)
	for n in mini(_roots.size(), 8):
		_burn_at(_roots.pick_random(), n * 0.07)
	await get_tree().create_timer(FIRE_SPREADS).timeout
	for other in _all.duplicate():
		if other.host == null and other.global_position.distance_to(from) < reach + other.reach + 0.4:
			other._on_heated(other.global_position)


## A flame that runs up one of the plants.
func _burn_at(root: Vector3, wait: float) -> void:
	await get_tree().create_timer(wait).timeout
	var flame := Flame.new()
	flame.shines = false
	flame.warms = false
	flame.tall = randf_range(0.35, 0.7) * minf(reach, 1.0)
	flame.position = to_local(root) if host == null else root - position
	add_child(flame)
	flame.flare(0.2)
	await get_tree().create_timer(randf_range(0.6, 1.1)).timeout
	flame.die_down(0.35)


## Water makes it grow. Frost turns it white, but it lives.
func _on_doused(at: Vector3, near: float) -> void:
	if _going or asleep or open_water or _now < 1.5 or not is_inside_tree() or at.distance_to(global_position) > reach + near * 0.5:
		return
	await get_tree().create_timer(0.25).timeout
	if _going or not is_inside_tree():
		return
	if Frost.slippery(global_position):
		_frost = 1.0
	elif not lush:
		lush = true
		refresh()


func _on_blown(centre: Vector3, near: float, wind: Vector3) -> void:
	if not asleep and is_inside_tree() and centre.distance_to(global_position) < near + reach:
		if _gust.length() < 0.2 and _now > _full_again:
			_full_again = _now + randf_range(1.5, 3.0)
			_shed(5)
		# Straight up means that it blows outwards, all round.
		var way := (global_position - centre).normalized() * wind.length() if absf(wind.y) > absf(wind.x) + absf(wind.z) else wind
		_gust = (way * 0.09).limit_length(1.0)
