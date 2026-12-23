class_name Water
extends Node3D
## The game's own water engine. Water is ground water, falling drops, or litres
## held in a vessel, and only moves between them: none is made or lost, except
## what slowly soaks away.
##
## Ground water uses the "virtual pipes" method: every square of ground trades
## water with its four neighbours, faster the more their surfaces differ. Only
## wet squares and their neighbours exist, so dry ground costs nothing. Water that lies
## still costs next to nothing either: each square has its turn to soak away and to be
## drawn again, once in a while.
##
## Ink and soil can be in it. They go where the water takes them, and thin out where
## more water comes. With enough soil in it, it is mud: that lies in a heap until the
## heap is too steep, and keeps the print of any foot. A tint is how much of some water
## is ink, and how much is soil, each from 0 to 1.

const SIDE := 0.15
const AREA := SIDE * SIDE
const GRAVITY := 9.8
## Water this shallow clings to the stones and soaks away instead of flowing.
const FILM := 0.001
## Water this deep can be seen, and is there for whatever comes to it.
const SEEN := FILM * 0.5
const SOAK := 1.2e-5
## A spot where water lies longer is given up once it was dry this many times in a row.
const DRY_LOOKS := 6
## How much of its speed is left to it from one time that it flows to the next.
const FLOW_KEPT := 0.9526
const DROP_LITRES := 0.02
const MOST_DROPS := 300
## Ice lets water through in more and more places over its last seconds.
const THAWS_OVER := 9.0
## A step down of more than this turns the water into falling drops.
const FALL := 0.3
const MOST_SQUARES := 1600
## A sheet of ice goes over what is this much higher or lower than its middle, in metres.
const FILLS_UP_TO := 1.0
## When there are that many, this many of the thinnest and farthest off give way to new water,
## but none that is nearer to it than so many metres. It tries that once a second at most.
const GIVE_WAY := 300
const KEEPS_NEAR := 3.0
## Mud only starts to run where it stands this much higher than what is next to it, and
## this little of its speed is left to it from one time that it flows to the next.
const STANDS := 0.014
const THICK := 0.21
## From this much soil in it, it is mud. And how much of it a foot presses aside.
const MUDDY := 0.4
const PRESSED := 0.4
## What ink and mud look like in the air.
const INK := Color("1d1b2c")
const MUD := Color("6a4f32")

const UNKNOWN := -9
const FALLS := -2
const WALL := -1
const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const EAST := 0
const WEST := 1
const SOUTH := 2
const NORTH := 3
## The squares round one, the four of WAYS first. Each one's opposite is next to it.
const AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1)]
## Which three of those meet a square at each of its corners.
const MEET := [[1, 3, 5], [0, 3, 7], [0, 2, 4], [1, 2, 6]]
## Its surface is drawn this far above where it is, so that no stone sticks out of it.
const LIES := 0.008
## Moments until every square has had its turn.
const TURNS := 120
## Seconds between two drawings while the water runs, and once it lies still. And the most
## squares in one drawing. The others come next.
const DRAWS := 0.05
const DRAWS_STILL := 0.2
const MOST_DRAWN := 320
## A square whose water changes by less than this can wait for its turn. After so many times
## of that it lies still, until something stirs it.
const NOTICED := 4e-6
const CALM := 20
## The most squares that find out in one moment what is round them. That takes a ray or two for
## each side, so the others wait for the next, and nothing runs there until then.
const LOOKS := 60
const ALONE := 1
const WITH_THOSE_ROUND_IT := 2
const LISTED := 3

## Litres soaked into the ground or run into the sea, to check the sums.
var soaked := 0.0

# One entry a square. `_flow_e` and `_flow_s` are in cubic metres a second.
var _where: Array[Vector3i] = []
var _index: Dictionary[Vector3i, int] = {}
var _free: Array[int] = []
var _depth := PackedFloat32Array()
## Metres of ink and of soil in that depth.
var _ink := PackedFloat32Array()
var _soil := PackedFloat32Array()
var _ground := PackedFloat32Array()
var _flow_e := PackedFloat32Array()
var _flow_s := PackedFloat32Array()
var _links: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
## Eight for each square: those of AROUND that exist, or -1.
var _round := PackedInt32Array()
## The squares that had water running to the east and to the south of them just now.
var _ran_e := PackedInt32Array()
var _ran_s := PackedInt32Array()
var _turn := 0
## For how many moments each of them has been calm.
var _calm := PackedByteArray()
var _spill: Dictionary[int, float] = {}
## Squares that are ice, and how many seconds they stay so. And how far they reach.
var _frozen: Dictionary[int, float] = {}
var _ice_from := Vector3.ZERO
var _ice_to := Vector3.ZERO
## Where ice was broken, and doesn't set again by itself: [place, how far round it, for how
## many seconds yet].
var _open: Array[Array] = []
## Spots where water lies longer than it would by itself: [middle, reach, how many times as
## long, how often it was dry]. And how many times as long that is for each square there.
var _kept: Array[Array] = []
var _longer: Dictionary[int, float] = {}

var _drop_at := PackedVector3Array()
var _drop_speed := PackedVector3Array()
var _drop_litres := PackedFloat32Array()
var _drop_tint := PackedVector2Array()
## True while there is ink or soil in any of it.
var _is_mixed := false
var _prints: MudPrints

## Four corners for each square, and which squares have to be drawn again.
var _points := PackedVector3Array()
var _depths := PackedVector2Array()
var _tints := PackedVector2Array()
var _order := PackedInt32Array()
var _redo := PackedByteArray()
var _next_drawn := 0
var _is_running := false
var _has_flowed := false

var _surface := MeshInstance3D.new()
var _surface_mesh := ArrayMesh.new()
var _surface_skin := ShaderMaterial.new()
var _drops := MultiMeshInstance3D.new()
var _since_draw := 0.0
var _since_tidy := 0.0
var _since_room := 1.0
var _since_thaw := 0.0


func _ready() -> void:
	_surface_skin.shader = load("res://matter/ground_water.gdshader")
	_surface.mesh = _surface_mesh
	_surface.material_override = _surface_skin
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_surface)
	var bead := SphereMesh.new()
	bead.radius = 0.016
	bead.height = 0.034
	bead.radial_segments = 5
	bead.rings = 2
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = bead
	many.instance_count = MOST_DROPS
	many.visible_instance_count = 0
	_drops.multimesh = many
	var skin := Shapes.flat(Color.WHITE)
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	_drops.material_override = skin
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_drops.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	add_child(_drops)


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_move_drops(delta)
	if _index.is_empty():
		return
	_since_thaw += delta
	if _since_thaw > 0.1:
		_thaw(_since_thaw)
		_since_thaw = 0.0
	for n in range(_turn, _depth.size(), TURNS):
		_soak(n, TURNS * delta)
	_turn = (_turn + 1) % TURNS
	_since_draw += delta
	_since_tidy += delta
	_since_room += delta
	# It flows in one moment and is drawn or tidied in the other, so that none has all the work.
	_has_flowed = not _has_flowed
	if _has_flowed:
		_flow(delta * 2.0)
	elif _since_draw > (DRAWS if _is_running else DRAWS_STILL):
		_since_draw = 0.0
		_draw_surface()
	elif _since_tidy > 1.0:
		_since_tidy = 0.0
		_tidy()


# --- Asking and adding ---------------------------------------------------------

func litres_on_ground() -> float:
	var sum := 0.0
	for n in _depth.size():
		sum += _depth[n]
	return sum * AREA * 1000.0


func litres_in_air() -> float:
	var sum := 0.0
	for litres in _drop_litres:
		sum += litres
	return sum


## Depth in metres at a point on the ground.
func depth_at(at: Vector3) -> float:
	var n := _square_at(at)
	return _depth[n] if n >= 0 and not _frozen.has(n) else 0.0


func is_frozen(at: Vector3) -> bool:
	return _frozen.has(_square_at(at))


## Mud that has frozen: it bears whoever walks on it, isn't slippery, and keeps its prints.
func is_hard_mud(at: Vector3) -> bool:
	var n := _square_at(at)
	return _is_mixed and _frozen.has(n) and _soil[n] > _depth[n] * MUDDY


## How much of the water here is ink, and how much is soil.
func tint_at(at: Vector3) -> Vector2:
	var n := _square_at(at)
	return _tint(n) if n >= 0 else Vector2.ZERO


func _tint(n: int) -> Vector2:
	return Vector2(_ink[n], _soil[n]) / maxf(_depth[n], 0.00001) if _is_mixed else Vector2.ZERO


func is_mud(at: Vector3) -> bool:
	return _is_mixed and depth_at(at) > 0.002 and tint_at(at).y > MUDDY


## How high up what lies here ends.
func top_at(at: Vector3) -> float:
	var n := _square_at(at)
	return _ground[n] + _depth[n] + LIES if n >= 0 else at.y


## A foot that comes down here presses the mud aside, and leaves its print in it. `turn` is
## how the foot is turned, and `left` is 1 for the left one.
func tread(at: Vector3, turn: Basis, left: int) -> void:
	if not is_mud(at):
		return
	if _prints == null:
		_prints = MudPrints.new(self)
		add_child(_prints)
	_prints.add(Transform3D(turn, at), left)
	var along := -turn.z
	var side := along.cross(Vector3.UP).normalized() * SIDE
	for far: float in [-0.08, 0.08]:
		var n := _square_at(at + along * far)
		if n < 0 or _soil[n] < _depth[n] * MUDDY:
			continue
		for way: Vector3 in [side, -side]:
			var other := _square_at(at + along * far + way)
			if other >= 0 and other != n and not _frozen.has(other):
				_move(n, other, _depth[n] * PRESSED * 0.5)


## Takes this many metres of what is in one square to another.
func _move(from: int, to: int, deep: float) -> void:
	var share := clampf(deep / maxf(_depth[from], 0.00001), 0.0, 1.0)
	for those: PackedFloat32Array in [_depth, _ink, _soil]:
		those[to] += those[from] * share
		those[from] -= those[from] * share
	_stir(from)
	_stir(to)


## Sets the water round a spot hard. It keeps its place and its litres. Where it is
## shallow it thaws first. `only_new` leaves what is hard already as it is, for water
## that runs onto cold ground.
func freeze(at: Vector3, reach: float, seconds: float, only_new := false) -> int:
	var count := 0
	if only_new and _frozen.size() >= _index.size():
		return 0
	if _frozen.is_empty():
		_ice_from = at
		_ice_to = at
	_ice_from = _ice_from.min(at - Vector3.ONE * reach)
	_ice_to = _ice_to.max(at + Vector3.ONE * reach)
	for where: Vector3i in _index:
		var n := _index[where]
		if _depth[n] > SEEN and _middle(n).distance_to(at) < reach and not (only_new and (_frozen.has(n) or _is_open(n))):
			_frozen[n] = seconds * (0.5 + 0.5 * smoothstep(0.0, 0.01, _depth[n])) * randf_range(0.94, 1.06)
			for way in 4:
				var other := _links[way][n]
				if other >= 0:
					_links[way ^ 1][other] = WALL
				_links[way][n] = WALL
			_flow_e[n] = 0.0
			_flow_s[n] = 0.0
			_stir(n)
			count += 1
	return count


## Fills up a round patch of ground until water lies so deep everywhere in it, whether it is
## a hump or a hollow. It is for a sheet of ice, which freezes before anything can run off, and
## for mud, which is too thick to run.
func fill_in(at: Vector3, reach: float, deep: float, tint := Vector2.ZERO) -> void:
	var out := ceili(reach / SIDE)
	var middle := Vector2i(floori(at.x / SIDE), floori(at.z / SIDE))
	for x in range(-out, out + 1):
		for z in range(-out, out + 1):
			var here := (Vector2(middle + Vector2i(x, z)) + Vector2(0.5, 0.5)) * SIDE
			if here.distance_to(Vector2(at.x, at.z)) > reach:
				continue
			var hit := Matter.current.ray(Vector3(here.x, at.y + FILLS_UP_TO, here.y), Vector3(here.x, at.y - FILLS_UP_TO, here.y), Matter.GROUND | Matter.BIG)
			if hit.is_empty() or hit.normal.y < 0.7:
				continue
			var lies := depth_at(hit.position)
			if lies < deep:
				_add_to_ground(hit.position, (deep - lies) * AREA * 1000.0, not (hit.collider.collision_layer & Matter.GROUND), tint)


## Where there is ice this near to a place.
func ice_near(at: Vector3, reach: float) -> PackedVector3Array:
	var places := PackedVector3Array()
	for n: int in _frozen:
		if _middle(n).distance_to(at) < reach:
			places.append(_middle(n))
	return places


## Where ice has been broken the water doesn't set again for so many seconds, unless somebody
## freezes it anew.
func keep_open(at: Vector3, reach: float, seconds: float) -> void:
	_open.append([at, reach, seconds])


func _is_open(n: int) -> bool:
	return _open.any(func(hole: Array) -> bool: return _middle(n).distance_to(hole[0]) < hole[1])


func melt(at: Vector3, reach: float) -> void:
	for n: int in _frozen:
		if _middle(n).distance_to(at) < reach:
			_frozen[n] = minf(_frozen[n], randf_range(0.05, 0.6))


## Ice that would have lasted for ever goes the usual way from now on.
func let_thaw(at: Vector3, reach: float) -> void:
	for n: int in _frozen:
		if _frozen[n] == INF and _middle(n).distance_to(at) < reach:
			_frozen[n] = randf_range(0.6, 1.0) * THAWS_OVER


## Fires thaw the ice round them by up to this many seconds.
func warm(spots: Array[Vector4], seconds: float) -> void:
	if _frozen.is_empty():
		return
	for spot in spots:
		var at := Vector3(spot.x, spot.y, spot.z)
		if (at - at.clamp(_ice_from, _ice_to)).length() > spot.w:
			continue
		for n: int in _frozen:
			var near := 1.0 - _middle(n).distance_to(at) / spot.w
			if near > 0.0:
				_frozen[n] -= near * seconds


func _thaw(seconds: float) -> void:
	for hole in _open:
		hole[2] -= seconds
	_open = _open.filter(func(hole: Array) -> bool: return hole[2] > 0.0)
	for n: int in _frozen.keys():
		_frozen[n] -= seconds
		if _frozen[n] < THAWS_OVER:
			_stir(n)
		if _frozen[n] <= 0.0:
			_let_go(n)


## It is ice no more, and can run again.
func _let_go(n: int) -> void:
	_frozen.erase(n)
	for way in 4:
		_links[way][n] = UNKNOWN
		var other: int = _index.get(_where[n] + Vector3i(WAYS[way].x, 0, WAYS[way].y), -1)
		if other >= 0:
			_links[way ^ 1][other] = UNKNOWN
			_stir(other)


## What comes to lie here now lies so many times as long as it would by itself.
func keep(at: Vector3, reach: float, times: float) -> void:
	# A spell that goes off again and again in one place counts once.
	_kept = _kept.filter(func(spot: Array) -> bool: return at.distance_to(spot[0]) > 1.0 or reach < spot[1] or times < spot[2])
	_kept.append([at, reach, times, 0])


## Which way the water runs here, in metres a second.
func current_at(at: Vector3) -> Vector3:
	var n := _square_at(at)
	if n < 0 or _depth[n] < FILM:
		return Vector3.ZERO
	return (Vector3(_flow_e[n], 0, _flow_s[n]) / (SIDE * _depth[n])).limit_length(2.0)


func add_drop(at: Vector3, speed: Vector3, litres: float, tint := Vector2.ZERO) -> void:
	if _drop_at.size() >= MOST_DROPS:
		if litres > 0.0:
			_land(at, litres, tint)
		return
	_drop_at.append(at)
	_drop_speed.append(speed)
	_drop_litres.append(litres)
	_drop_tint.append(tint)


## Sends water from one point to another in an arc, as drops.
func pour(from: Vector3, to: Vector3, litres: float, tint := Vector2.ZERO) -> void:
	var time := sqrt(maxf(from.y - to.y, 0.02) * 2.0 / GRAVITY)
	var speed := Vector3(to.x - from.x, 0, to.z - from.z) / time
	var pieces := maxi(roundi(litres / DROP_LITRES), 1)
	for n in pieces:
		var wobble := Vector3(randf_range(-1, 1), randf_range(-0.6, 0.2), randf_range(-1, 1)) * 0.05
		add_drop(from + wobble * 0.2, speed + wobble, litres / pieces, tint)


## Wind pushes drops about.
func push_drops(centre: Vector3, reach: float, wind: Vector3) -> void:
	for n in _drop_at.size():
		if _drop_at[n].distance_to(centre) < reach:
			_drop_speed[n] += wind


## Litres of water, of mud and of ice that lie within reach of a spot. Mud is mud, hard or not.
func lies_near(at: Vector3, reach: float) -> Vector3:
	var sum := Vector3.ZERO
	var out := ceili(reach / SIDE)
	for x in range(-out, out + 1):
		for z in range(-out, out + 1):
			if Vector2(x, z).length() * SIDE > reach:
				continue
			var n := _square_at(at + Vector3(x, 0, z) * SIDE)
			if n < 0 or _depth[n] < SEEN:
				continue
			var litres := _depth[n] * AREA * 1000.0
			if _is_mixed and _soil[n] > _depth[n] * MUDDY:
				sum.y += litres
			elif _frozen.has(n):
				sum.z += litres
			else:
				sum.x += litres
	return sum


## Stirs soil into the water round a spot, until so much of it is soil. From 0.4 it is mud.
func stir_soil(at: Vector3, reach: float, share: float) -> void:
	for where: Vector3i in _index:
		var n := _index[where]
		if _depth[n] > SEEN and not _frozen.has(n) and _middle(n).distance_to(at) < reach:
			_soil[n] = maxf(_soil[n], _depth[n] * share)
			_is_mixed = true
			_stir(n)


## Takes all the mud within reach of a spot, for something to be made of it. Gives back the
## squares that it lay on, in SIDEs, each with how high the ground is there and how deep the
## mud was.
func take_mud(at: Vector3, reach: float) -> Dictionary[Vector2i, Vector2]:
	var taken: Dictionary[Vector2i, Vector2] = {}
	for where: Vector3i in _index:
		var n := _index[where]
		if _depth[n] > SEEN and _soil[n] > _depth[n] * MUDDY and _middle(n).distance_to(at) < reach:
			if _frozen.has(n):
				_let_go(n)
			taken[Vector2i(where.x, where.z)] = Vector2(_ground[n], _depth[n])
			soaked += _depth[n] * AREA * 1000.0
			_depth[n] = 0.0
			_settle(n)
			_stir(n)
	return taken


## The footprints there, for what has been made of it. See MudPrints.
func take_prints(at: Vector3, reach: float, places: Array[Transform3D], sides: Array[int]) -> void:
	if _prints:
		_prints.take(at, reach, places, sides)


## The top of every wet square that touches the water at a spot, from there outwards, and
## no more than so many. Empty where it is dry.
func pool(at: Vector3, most := 400) -> PackedVector3Array:
	var found := PackedVector3Array()
	var first := -1
	var nearest := 0.6
	for where: Vector3i in _index:
		var n := _index[where]
		if _depth[n] > SEEN and not _frozen.has(n) and _middle(n).distance_to(at) < nearest:
			nearest = _middle(n).distance_to(at)
			first = n
	if first < 0:
		return found
	var seen: Dictionary[int, bool] = {first: true}
	var row: Array[int] = [first]
	var next := 0
	while next < row.size() and found.size() < most:
		var n := row[next]
		next += 1
		found.append(_middle(n) + Vector3.UP * _depth[n])
		for way in WAYS:
			var other: int = _index.get(_where[n] + Vector3i(way.x, 0, way.y), -1)
			if other >= 0 and not seen.has(other) and _depth[other] > SEEN and not _frozen.has(other) and absf(_ground[other] - _ground[n]) < FALL:
				seen[other] = true
				row.append(other)
	return found


## Roots take up this many litres from round a spot, or whatever there is.
func drink(at: Vector3, reach: float, most: float) -> float:
	var drunk := 0.0
	for where: Vector3i in _index:
		var n := _index[where]
		if drunk < most and _depth[n] > SEEN and not _frozen.has(n) and _middle(n).distance_to(at) < reach:
			var litres := minf(_depth[n] * AREA * 1000.0, most - drunk)
			_depth[n] -= litres / AREA / 1000.0
			_settle(n)
			_stir(n)
			drunk += litres
	soaked += drunk
	return drunk


## Looks again at what is a wall in here, from above, after something solid has come or gone.
func recheck(box: AABB) -> void:
	if _index.is_empty():
		return
	var from := Vector3i(((box.position - Vector3.ONE * SIDE) / SIDE).floor())
	var to := Vector3i(((box.end + Vector3.ONE * SIDE) / SIDE).floor())
	for x in range(from.x, to.x + 1):
		for z in range(from.z, to.z + 1):
			for deck in 2:
				var n: int = _index.get(Vector3i(x, deck, z), -1)
				if n >= 0 and not _frozen.has(n):
					_part(n)
					_calm[n] = 0


## It has to find out again what is round it. So have those that knew it.
func _part(n: int) -> void:
	for way in 4:
		var other := _links[way][n]
		if other >= 0:
			_links[way ^ 1][other] = UNKNOWN
		_links[way][n] = UNKNOWN


## There is never more ink and soil than there is room for.
func _settle(n: int) -> void:
	_ink[n] = minf(_ink[n], _depth[n])
	_soil[n] = minf(_soil[n], _depth[n])


func _add_to_ground(at: Vector3, litres: float, deck: bool, tint := Vector2.ZERO) -> void:
	if at.y < 0.0:
		soaked += litres
		return
	var where := Vector3i(floori(at.x / SIDE), 1 if deck else 0, floori(at.z / SIDE))
	var n: int = _index.get(where, -1)
	if n < 0:
		if _index.size() >= MOST_SQUARES:
			_make_room(at)
		if _index.size() >= MOST_SQUARES:
			soaked += litres
			return
		n = _new_square(where, at.y)
	var deep := litres / 1000.0 / AREA
	_depth[n] += deep
	_stir(n)
	if tint != Vector2.ZERO:
		_is_mixed = true
		_ink[n] += deep * tint.x
		_soil[n] += deep * tint.y


# --- Drops -----------------------------------------------------------------------

func _move_drops(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var many := _drops.multimesh
	var n := 0
	while n < _drop_at.size():
		var from := _drop_at[n]
		_drop_speed[n] += Vector3.DOWN * GRAVITY * delta
		var to := from + _drop_speed[n] * delta
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Matter.GROUND | Matter.SMALL | Matter.BIG | Matter.BARRIER | Matter.SHELL))
		if hit.is_empty() and to.y > -1.0:
			_drop_at[n] = to
			n += 1
			continue
		var litres := _drop_litres[n]
		var speed := _drop_speed[n]
		var tint := _drop_tint[n]
		_remove_drop(n)
		if hit and hit.normal.y < 0.3 and to.y > -1.0:
			# It struck a wall, so it runs down it.
			add_drop(hit.position + hit.normal * 0.02, Vector3(0, speed.y * 0.3, 0), litres, tint)
			if _drop_at.size() >= MOST_DROPS:
				n += 1
		elif litres > 0.0:
			if hit:
				_land_on(hit.collider, hit.position, litres, tint)
			else:
				soaked += litres
	many.visible_instance_count = mini(_drop_at.size(), MOST_DROPS)
	for k in many.visible_instance_count:
		var stretch := clampf(_drop_speed[k].length() * 0.35, 0.8, 2.2) if _drop_litres[k] > 0.0 else 0.6
		many.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(1, stretch, 1)), _drop_at[k]))
		many.set_instance_color(k, tone(Color("8fd8f0") if _drop_litres[k] > 0.0 and k % 4 else Color("e4f6ff"), _drop_tint[k]))


## The colour of water with this much ink and soil in it.
static func tone(clear: Color, tint: Vector2) -> Color:
	return clear.lerp(MUD, clampf(tint.y * 2.0, 0.0, 1.0)).lerp(INK, clampf(tint.x * 2.5, 0.0, 1.0)) if tint != Vector2.ZERO else clear


func _remove_drop(n: int) -> void:
	var last := _drop_at.size() - 1
	_drop_at[n] = _drop_at[last]
	_drop_speed[n] = _drop_speed[last]
	_drop_litres[n] = _drop_litres[last]
	_drop_tint[n] = _drop_tint[last]
	_drop_tint.resize(last)
	_drop_at.resize(last)
	_drop_speed.resize(last)
	_drop_litres.resize(last)


func _land(at: Vector3, litres: float, tint: Vector2) -> void:
	var hit := Matter.current.ray(at, at + Vector3.DOWN * 20.0, Matter.GROUND | Matter.BIG)
	if hit:
		_add_to_ground(hit.position, litres, not (hit.collider.collision_layer & Matter.GROUND), tint)
	else:
		soaked += litres


func _land_on(body: Object, at: Vector3, litres: float, tint: Vector2) -> void:
	if body is Thing:
		var left := Matter.current.catch_water(body, litres, tint)
		if left > 0.0:
			# It runs off the thing, onto whatever is below.
			var under := Matter.current.ray(at + Vector3.UP * 0.01, at + Vector3.DOWN * 3.0, Matter.GROUND)
			for thing_free: Dictionary in [_below(body, at), under]:
				if thing_free:
					_add_to_ground(thing_free.position, left, not (thing_free.collider.collision_layer & Matter.GROUND), tint)
					return
			soaked += left
		return
	_add_to_ground(at, litres, not (body.collision_layer & Matter.GROUND), tint)
	if depth_at(at) > 0.004 and tint.y < MUDDY and randf() < 0.6:
		var out := Vector2.from_angle(randf() * TAU) * randf_range(0.3, 0.8)
		add_drop(at + Vector3.UP * (depth_at(at) + 0.01), Vector3(out.x, randf_range(1.0, 1.7), out.y), 0.0, tint)


func _below(body: Thing, at: Vector3) -> Dictionary:
	var ask := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.01, at + Vector3.DOWN * 3.0, Matter.GROUND | Matter.BIG, [body.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ask)


# --- Ground water ------------------------------------------------------------------

func _flow(delta: float) -> void:
	# 1. Only what is deeper than a film can run. It finds out who its neighbours are.
	var deep := PackedInt32Array()
	for n in _depth.size():
		if _depth[n] > FILM and _calm[n] < CALM and not _frozen.has(n):
			deep.append(n)
	var looked := 0
	for n in deep:
		if _links[EAST][n] == UNKNOWN or _links[WEST][n] == UNKNOWN or _links[SOUTH][n] == UNKNOWN or _links[NORTH][n] == UNKNOWN:
			looked += 1
			if looked > LOOKS:
				_calm[n] = 0
			else:
				_meet_neighbours(n)
	var east := _links[EAST]
	var west := _links[WEST]
	var south := _links[SOUTH]
	var north := _links[NORTH]
	# Where nothing runs any more, the pipe is still.
	_shut(_ran_e, east, _flow_e)
	_shut(_ran_s, south, _flow_s)
	# The pipes with something in them: those of each deep square, to all four sides.
	_ran_e.clear()
	_ran_s.clear()
	for n in deep:
		if east[n] >= 0:
			_ran_e.append(n)
		if south[n] >= 0:
			_ran_s.append(n)
		var w := west[n]
		if w >= 0 and (_depth[w] <= FILM or _calm[w] >= CALM):
			_ran_e.append(w)
		var u := north[n]
		if u >= 0 and (_depth[u] <= FILM or _calm[u] >= CALM):
			_ran_s.append(u)
	# 2. Each pipe speeds up with the difference between its two surfaces.
	_speed_up(_ran_e, east, _flow_e, delta)
	_speed_up(_ran_s, south, _flow_s, delta)
	if _is_mixed:
		_thicken(_ran_e, east, _flow_e)
		_thicken(_ran_s, south, _flow_s)
	# 3. Nobody gives away more than they have.
	for n in deep:
		var w := west[n]
		var u := north[n]
		var out := maxf(_flow_e[n], 0.0) + maxf(_flow_s[n], 0.0)
		if w >= 0:
			out += maxf(-_flow_e[w], 0.0)
		if u >= 0:
			out += maxf(-_flow_s[u], 0.0)
		var most := _depth[n] * AREA / delta
		if out > most:
			var share := most / out
			if _flow_e[n] > 0.0:
				_flow_e[n] *= share
			if _flow_s[n] > 0.0:
				_flow_s[n] *= share
			if w >= 0 and _flow_e[w] < 0.0:
				_flow_e[w] *= share
			if u >= 0 and _flow_s[u] < 0.0:
				_flow_s[u] *= share
	if _is_mixed:
		var ink := _ink.duplicate()
		var soil := _soil.duplicate()
		_carry_along(_ran_e, east, _flow_e, ink, soil, delta)
		_carry_along(_ran_s, south, _flow_s, ink, soil, delta)
		_ink = ink
		_soil = soil
	# 4. Water leaves, and arrives.
	_run(_ran_e, east, _flow_e, delta)
	_run(_ran_s, south, _flow_s, delta)
	for n in deep:
		_calm[n] += 1
		if _is_mixed:
			_settle(n)
		if _depth[n] > FILM and (east[n] == FALLS or west[n] == FALLS or south[n] == FALLS or north[n] == FALLS):
			_fall(n, delta)


## Pipes that lead nowhere now, and those with still water at both their ends.
func _shut(pipes: PackedInt32Array, links: PackedInt32Array, flows: PackedFloat32Array) -> void:
	for n in pipes:
		var other := links[n]
		if other < 0 or ((_depth[n] <= FILM or _calm[n] >= CALM) and (_depth[other] <= FILM or _calm[other] >= CALM)):
			flows[n] = 0.0


func _speed_up(pipes: PackedInt32Array, links: PackedInt32Array, flows: PackedFloat32Array, delta: float) -> void:
	var push := delta * 4.0 * GRAVITY
	for n in pipes:
		var other := links[n]
		var here := _depth[n]
		var there := _depth[other]
		var drop := here + _ground[n] - there - _ground[other]
		var flow := flows[n] * FLOW_KEPT + push * minf(here if drop > 0.0 else there, 0.05) * drop
		# A film stays where it is.
		flows[n] = 0.0 if (flow > 0.0 and here < FILM) or (flow < 0.0 and there < FILM) else flow


func _run(pipes: PackedInt32Array, links: PackedInt32Array, flows: PackedFloat32Array, delta: float) -> void:
	for n in pipes:
		var deep := flows[n] * delta / AREA
		var other := links[n]
		_depth[n] = maxf(_depth[n] - deep, 0.0)
		_depth[other] = maxf(_depth[other] + deep, 0.0)
		if absf(deep) > NOTICED:
			_redo[n] = WITH_THOSE_ROUND_IT
			_redo[other] = WITH_THOSE_ROUND_IT
			_calm[n] = 0
			_calm[other] = 0
			_is_running = true


## One square has its turn to soak away.
func _soak(n: int, seconds: float) -> void:
	if _depth[n] > 0.0 and not _frozen.has(n):
		var gone := minf(_depth[n], SOAK * seconds / (_longer.get(n, 1.0) as float))
		soaked += gone * AREA * 1000.0
		_depth[n] -= gone
		if _is_mixed:
			_settle(n)
	_redo[n] = maxi(_redo[n], ALONE)


## Something happens to the water here.
func _stir(n: int) -> void:
	_redo[n] = WITH_THOSE_ROUND_IT
	_calm[n] = 0
	_is_running = true


## Mud is slow, and stands in a heap that isn't too steep.
func _thicken(pipes: PackedInt32Array, links: PackedInt32Array, flows: PackedFloat32Array) -> void:
	for n in pipes:
		var flow := flows[n]
		var other := links[n]
		var giver := n if flow > 0.0 else other
		if flow == 0.0 or _soil[giver] <= 0.0:
			continue
		var thick := clampf(_soil[giver] / maxf(_depth[giver], 0.00001) * 1.6, 0.0, 1.0)
		var drop := absf(_depth[n] + _ground[n] - _depth[other] - _ground[other])
		flows[n] = 0.0 if drop < STANDS * thick else flow * lerpf(1.0, THICK, thick)


## Ink and soil go where the water takes them.
func _carry_along(pipes: PackedInt32Array, links: PackedInt32Array, flows: PackedFloat32Array, ink: PackedFloat32Array, soil: PackedFloat32Array, delta: float) -> void:
	for n in pipes:
		var flow := flows[n]
		var other := links[n]
		var giver := n if flow > 0.0 else other
		if flow == 0.0 or (_ink[giver] <= 0.0 and _soil[giver] <= 0.0):
			continue
		var taker := other if flow > 0.0 else n
		var share := clampf(absf(flow) * delta / AREA / maxf(_depth[giver], 0.00001), 0.0, 1.0)
		ink[giver] -= _ink[giver] * share
		ink[taker] += _ink[giver] * share
		soil[giver] -= _soil[giver] * share
		soil[taker] += _soil[giver] * share


## Water runs over an edge and leaves as drops.
func _fall(n: int, delta: float) -> void:
	var tint := _tint(n)
	var lost := minf(_depth[n] - FILM, _depth[n] * sqrt(2.0 * GRAVITY * _depth[n]) * delta / SIDE) * (1.0 - 0.9 * minf(tint.y, 1.0))
	_depth[n] -= lost
	_stir(n)
	if tint != Vector2.ZERO:
		_ink[n] -= lost * tint.x
		_soil[n] -= lost * tint.y
	var spill: float = _spill.get(n, 0.0) + lost * AREA * 1000.0
	if spill >= DROP_LITRES * 0.5:
		for way in 4:
			if _links[way][n] == FALLS:
				var out := Vector3(WAYS[way].x, 0, WAYS[way].y)
				add_drop(_middle(n) + out * SIDE * 0.6 + Vector3.UP * 0.01, out * 0.35, spill, tint)
				break
		spill = 0.0
	_spill[n] = spill


func _meet_neighbours(n: int) -> void:
	for way in 4:
		if _links[way][n] == UNKNOWN:
			var other := _look_at(n, WAYS[way])
			_links[way][n] = other
			if other >= 0:
				_links[way ^ 1][other] = n
	_redo[n] = WITH_THOSE_ROUND_IT


## What lies one square over: a square, a wall or a drop.
func _look_at(n: int, way: Vector2i) -> int:
	var here := _where[n]
	var middle := _middle(n)
	var over := middle + Vector3(way.x, 0, way.y) * SIDE
	if Matter.current.ray(middle + Vector3.UP * 0.06, over + Vector3.UP * 0.06, Matter.BARRIER):
		return WALL
	var ask := PhysicsRayQueryParameters3D.create(over + Vector3.UP * 0.35, over + Vector3.DOWN * 6.0, Matter.GROUND | Matter.BIG)
	ask.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ask)
	if hit.is_empty():
		return FALLS
	if hit.normal == Vector3.ZERO:
		return WALL
	if middle.y - hit.position.y > FALL or hit.position.y < 0.0:
		return FALLS
	var deck := 0 if hit.collider.collision_layer & Matter.GROUND else 1
	if hit.collider is Thing:
		return WALL
	var where := Vector3i(here.x + way.x, deck, here.z + way.y)
	if _index.has(where):
		return WALL if _frozen.has(_index[where]) else _index[where]
	return _new_square(where, hit.position.y) if _index.size() < MOST_SQUARES else WALL


func _new_square(where: Vector3i, ground: float) -> int:
	var n: int
	if _free.is_empty():
		n = _depth.size()
		_where.append(where)
		_depth.append(0.0)
		_ink.append(0.0)
		_soil.append(0.0)
		_ground.append(ground)
		_flow_e.append(0.0)
		_flow_s.append(0.0)
		for way in 4:
			_links[way].append(UNKNOWN)
		_round.resize(n * 8 + 8)
		_redo.append(0)
		_calm.append(0)
		for those: Variant in [_points, _depths, _tints]:
			those.resize(n * 4 + 4)
		_order.append_array([n * 4, n * 4 + 1, n * 4 + 2, n * 4, n * 4 + 2, n * 4 + 3])
	else:
		n = _free.pop_back()
		_where[n] = where
		_ground[n] = ground
	for k in 8:
		var other: int = _index.get(where + Vector3i(AROUND[k].x, 0, AROUND[k].y), -1)
		_round[n * 8 + k] = other
		if other >= 0:
			_round[other * 8 + (k ^ 1)] = n
	_index[where] = n
	_stir(n)
	return n


## Forgets squares that have dried out.
## The film that lies farthest from a spot soaks away, so that new water has room there.
func _make_room(at: Vector3) -> void:
	if _since_room < 1.0:
		return
	_since_room = 0.0
	var thin: Dictionary[int, float] = {}
	var farthest := 0.0
	for where: Vector3i in _index:
		var n := _index[where]
		var off := _middle(n).distance_to(at)
		if _depth[n] <= FILM and off > KEEPS_NEAR and not _frozen.has(n):
			thin[n] = off
			farthest = maxf(farthest, off)
	var gone := 0
	for share: float in [0.7, 0.4, 0.0]:
		for n: int in thin:
			if gone < GIVE_WAY and thin[n] >= farthest * share and _depth[n] > 0.0:
				soaked += _depth[n] * AREA * 1000.0
				_depth[n] = 0.0
				_settle(n)
				_stir(n)
				gone += 1
	_tidy()


func _tidy() -> void:
	if _kept:
		_look_at_kept(_kept.pop_front() as Array)
	for where: Vector3i in _index.keys():
		var n := _index[where]
		if _depth[n] > 0.0:
			continue
		var needed := false
		for way in 4:
			var other := _links[way][n]
			needed = needed or (other >= 0 and _depth[other] > FILM)
		if needed:
			continue
		_part(n)
		for k in 8:
			var other := _round[n * 8 + k]
			if other >= 0:
				_round[other * 8 + (k ^ 1)] = -1
			_round[n * 8 + k] = -1
		_flow_e[n] = 0.0
		_flow_s[n] = 0.0
		_ink[n] = 0.0
		_soil[n] = 0.0
		_fold_up(n)
		_index.erase(where)
		_longer.erase(n)
		_free.append(n)
	if _index.is_empty():
		_forget_all()
	elif _is_mixed:
		_is_mixed = _index.values().any(func(n: int) -> bool: return _ink[n] > 0.0 or _soil[n] > 0.0)
		if not _is_mixed:
			_tints.fill(Vector2.ZERO)


## Water has come to one of the spots where it lies longer, or it has gone from there. They
## are looked at one by one, because there can be many squares.
func _look_at_kept(spot: Array) -> void:
	spot[3] += 1
	for where: Vector3i in _index:
		var n := _index[where]
		if _depth[n] > 0.0 and _middle(n).distance_to(spot[0]) < float(spot[1]):
			_longer[n] = maxf(_longer.get(n, 1.0), spot[2])
			spot[3] = 0
	if spot[3] < DRY_LOOKS:
		_kept.append(spot)


## It is dry everywhere.
func _forget_all() -> void:
	_surface_mesh.clear_surfaces()
	_is_mixed = false
	_longer.clear()
	for those: Variant in [_where, _free, _depth, _ink, _soil, _ground, _flow_e, _flow_s, _round, _ran_e, _ran_s, _spill, _points, _depths, _tints, _order, _redo, _calm]:
		those.clear()
	for way in 4:
		_links[way].clear()


func _square_at(at: Vector3) -> int:
	var x := floori(at.x / SIDE)
	var z := floori(at.z / SIDE)
	for deck in 2:
		var n: int = _index.get(Vector3i(x, deck, z), -1)
		if n >= 0 and absf(_ground[n] - at.y) < 0.2:
			return n
	return -1


## What is in the wettest square here and round here. Its dry edge has the same colour.
func _stain(n: int) -> Vector2:
	var wettest := n
	for way in 4:
		var other := _links[way][n]
		if other >= 0 and _depth[other] > _depth[wettest]:
			wettest = other
	return _tint(wettest)


func _middle(n: int) -> Vector3:
	return Vector3((_where[n].x + 0.5) * SIDE, _ground[n], (_where[n].z + 0.5) * SIDE)


# --- Drawing ----------------------------------------------------------------------

## One quad a square. Corners share the average of the squares that meet there,
## which rounds the edge of a pool. The shader turns depth into flat colours.
func _draw_surface() -> void:
	var those := PackedInt32Array()
	var count := _redo.size()
	_is_running = false
	for step in count:
		var n := (_next_drawn + step) % count
		if _redo[n] == 0 or _redo[n] == LISTED:
			continue
		if those.size() >= MOST_DRAWN:
			_next_drawn = n
			_is_running = true
			break
		if _redo[n] == WITH_THOSE_ROUND_IT:
			for k in 8:
				var other := _round[n * 8 + k]
				if other >= 0 and _redo[other] == 0:
					_redo[other] = LISTED
					those.append(other)
		_redo[n] = LISTED
		those.append(n)
	for n in those:
		_redo[n] = 0
		_draw_square(n)
	if those.is_empty():
		return
	_surface_mesh.clear_surfaces()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_TEX_UV] = _depths
	arrays[Mesh.ARRAY_TEX_UV2] = _tints
	arrays[Mesh.ARRAY_INDEX] = _order
	_surface_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## Its corners are written out one by one, because nothing in here runs more often.
func _draw_square(n: int) -> void:
	var here := _depth[n]
	if here <= 0.00003 and not _is_beside_water(n):
		_fold_up(n)
		return
	var level := _ground[n]
	var deep_0 := here
	var deep_1 := here
	var deep_2 := here
	var deep_3 := here
	var high_0 := level
	var high_1 := level
	var high_2 := level
	var high_3 := level
	var met_0 := 1.0
	var met_1 := 1.0
	var met_2 := 1.0
	var met_3 := 1.0
	var other := _round[n * 8]
	if other >= 0:
		deep_1 += _depth[other]
		deep_2 += _depth[other]
		high_1 += _ground[other]
		high_2 += _ground[other]
		met_1 += 1.0
		met_2 += 1.0
	other = _round[n * 8 + 1]
	if other >= 0:
		deep_0 += _depth[other]
		deep_3 += _depth[other]
		high_0 += _ground[other]
		high_3 += _ground[other]
		met_0 += 1.0
		met_3 += 1.0
	other = _round[n * 8 + 2]
	if other >= 0:
		deep_2 += _depth[other]
		deep_3 += _depth[other]
		high_2 += _ground[other]
		high_3 += _ground[other]
		met_2 += 1.0
		met_3 += 1.0
	other = _round[n * 8 + 3]
	if other >= 0:
		deep_0 += _depth[other]
		deep_1 += _depth[other]
		high_0 += _ground[other]
		high_1 += _ground[other]
		met_0 += 1.0
		met_1 += 1.0
	other = _round[n * 8 + 4]
	if other >= 0:
		deep_2 += _depth[other]
		high_2 += _ground[other]
		met_2 += 1.0
	other = _round[n * 8 + 5]
	if other >= 0:
		deep_0 += _depth[other]
		high_0 += _ground[other]
		met_0 += 1.0
	other = _round[n * 8 + 6]
	if other >= 0:
		deep_3 += _depth[other]
		high_3 += _ground[other]
		met_3 += 1.0
	other = _round[n * 8 + 7]
	if other >= 0:
		deep_1 += _depth[other]
		high_1 += _ground[other]
		met_1 += 1.0
	var x := _where[n].x * SIDE
	var z := _where[n].z * SIDE
	_points[n * 4] = Vector3(x, (high_0 + deep_0) / met_0 + LIES, z)
	_points[n * 4 + 1] = Vector3(x + SIDE, (high_1 + deep_1) / met_1 + LIES, z)
	_points[n * 4 + 2] = Vector3(x + SIDE, (high_2 + deep_2) / met_2 + LIES, z + SIDE)
	_points[n * 4 + 3] = Vector3(x, (high_3 + deep_3) / met_3 + LIES, z + SIDE)
	_depths[n * 4] = Vector2(deep_0 / 4.0, 0.0)
	_depths[n * 4 + 1] = Vector2(deep_1 / 4.0, 0.0)
	_depths[n * 4 + 2] = Vector2(deep_2 / 4.0, 0.0)
	_depths[n * 4 + 3] = Vector2(deep_3 / 4.0, 0.0)
	if _frozen:
		_ice_over(n)
	if _is_mixed:
		_tint_square(n)


## A dry square at the edge of some water is drawn too, for the edge to run out in.
func _is_beside_water(n: int) -> bool:
	for way in 4:
		var other := _links[way][n]
		if other >= 0 and _depth[other] > SEEN:
			return true
	return false


func _ice_over(n: int) -> void:
	for corner in 4:
		var ice := _ice_on(n)
		var met := 1
		for k: int in MEET[corner]:
			var other := _round[n * 8 + k]
			if other >= 0:
				ice += _ice_on(other)
				met += 1
		_depths[n * 4 + corner].y = ice / met


func _tint_square(n: int) -> void:
	var stain := _stain(n)
	for corner in 4:
		var depth := _depths[n * 4 + corner].x * 4.0
		var tint := Vector2(_ink[n], _soil[n])
		for k: int in MEET[corner]:
			var other := _round[n * 8 + k]
			if other >= 0:
				tint += Vector2(_ink[other], _soil[other])
		_tints[n * 4 + corner] = tint / depth if depth > 0.0001 else stain


## 1 for firm ice. In its last seconds it goes to 0.
func _ice_on(n: int) -> float:
	return clampf(_frozen.get(n, 0.0) / THAWS_OVER, 0.0, 1.0)


## A square that is dry has no size, so nothing is drawn there.
func _fold_up(n: int) -> void:
	for corner in 4:
		_points[n * 4 + corner] = _middle(n)
