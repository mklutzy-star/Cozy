class_name Water
extends Node3D
## The game's own water engine. Water is ground water, falling drops, or litres
## held in a vessel, and only moves between them: none is made or lost, except
## what slowly soaks away.
##
## Ground water uses the "virtual pipes" method: every square of ground trades
## water with its four neighbours, faster the more their surfaces differ. Only
## wet squares and their neighbours exist, so dry ground costs nothing.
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
const SOAK := 1.2e-5
const FLOW_KEPT := 0.976
const DROP_LITRES := 0.02
const MOST_DROPS := 300
## Ice lets water through in more and more places over its last seconds.
const THAWS_OVER := 9.0
## A step down of more than this turns the water into falling drops.
const FALL := 0.3
const MOST_SQUARES := 1600
## Mud only starts to run where it stands this much higher than what is next to it, and
## this little of its speed is left to it from one moment to the next.
const STANDS := 0.014
const THICK := 0.35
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
var _spill: Dictionary[int, float] = {}
## Squares that are ice, and how many seconds they stay so. And how far they reach.
var _frozen: Dictionary[int, float] = {}
var _ice_from := Vector3.ZERO
var _ice_to := Vector3.ZERO
## Spots round which nothing soaks away: [middle, reach]. And the squares there.
var _held: Array[Array] = []
var _staying: Dictionary[int, bool] = {}

## Drops in these fields hang in the air.
var stopped: Array[SpellField] = []

var _drop_at := PackedVector3Array()
var _drop_speed := PackedVector3Array()
var _drop_litres := PackedFloat32Array()
var _drop_tint := PackedVector2Array()
## True while there is ink or soil in any of it.
var _is_mixed := false
var _prints: MudPrints

var _surface := MeshInstance3D.new()
var _surface_mesh := ArrayMesh.new()
var _surface_skin := ShaderMaterial.new()
var _drops := MultiMeshInstance3D.new()
var _since_draw := 0.0
var _since_tidy := 0.0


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
	_thaw(delta)
	_flow(delta)
	_since_draw += delta
	if _since_draw > 0.05:
		_since_draw = 0.0
		_draw_surface()
	_since_tidy += delta
	if _since_tidy > 1.0:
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
	return _ground[n] + _depth[n] + 0.008 if n >= 0 else at.y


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


## Sets the water round a spot hard. It keeps its place and its litres. Where it is
## shallow it thaws first.
func freeze(at: Vector3, reach: float, seconds: float) -> int:
	var count := 0
	if _frozen.is_empty():
		_ice_from = at
		_ice_to = at
	_ice_from = _ice_from.min(at - Vector3.ONE * reach)
	_ice_to = _ice_to.max(at + Vector3.ONE * reach)
	for where: Vector3i in _index:
		var n := _index[where]
		if _depth[n] > FILM * 0.5 and _middle(n).distance_to(at) < reach:
			_frozen[n] = seconds * (0.5 + 0.5 * smoothstep(0.0, 0.01, _depth[n])) * randf_range(0.94, 1.06)
			for way in 4:
				var other := _links[way][n]
				if other >= 0:
					_links[way ^ 1][other] = WALL
				_links[way][n] = WALL
			_flow_e[n] = 0.0
			_flow_s[n] = 0.0
			count += 1
	return count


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


func _thaw(delta: float) -> void:
	for n: int in _frozen.keys():
		_frozen[n] -= delta
		if _frozen[n] <= 0.0:
			_frozen.erase(n)
			for way in 4:
				_links[way][n] = UNKNOWN
				var other: int = _index.get(_where[n] + Vector3i(WAYS[way].x, 0, WAYS[way].y), -1)
				if other >= 0:
					_links[way ^ 1][other] = UNKNOWN


## Nothing soaks away round this spot until it is let go again.
func hold(at: Vector3, reach: float) -> Array:
	var spot := [at, reach]
	_held.append(spot)
	return spot


func let_go(spot: Array) -> void:
	_held.erase(spot)
	_staying.clear()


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


## Roots take up this many litres from round a spot, or whatever there is.
func drink(at: Vector3, reach: float, most: float) -> float:
	var drunk := 0.0
	for where: Vector3i in _index:
		var n := _index[where]
		if drunk < most and _depth[n] > FILM and not _frozen.has(n) and _middle(n).distance_to(at) < reach:
			var litres := minf(_depth[n] * AREA * 1000.0, most - drunk)
			_depth[n] -= litres / AREA / 1000.0
			_settle(n)
			drunk += litres
	soaked += drunk
	return drunk


## Looks again at what is a wall, after a barrier appears or goes.
func recheck() -> void:
	for way in 4:
		_links[way].fill(UNKNOWN)
		for n: int in _frozen:
			_links[way][n] = WALL
	_flow_e.fill(0.0)
	_flow_s.fill(0.0)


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
			soaked += litres
			return
		n = _new_square(where, at.y)
	var deep := litres / 1000.0 / AREA
	_depth[n] += deep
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
		if stopped and stopped.any(func(field: SpellField) -> bool: return field.holds(from)):
			n += 1
			continue
		_drop_speed[n] += Vector3.DOWN * GRAVITY * delta
		var to := from + _drop_speed[n] * delta
		var door := SpellDoor.on_the_way(from, to)
		if door:
			var out := door.through(from, _drop_speed[n])
			_drop_at[n] = out.at
			_drop_speed[n] = out.going
			n += 1
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Matter.GROUND | Matter.SMALL | Matter.BIG | Matter.BARRIER | Matter.SHELL))
		if hit.is_empty() and to.y > -1.0:
			_drop_at[n] = to
			n += 1
			continue
		var litres := _drop_litres[n]
		var speed := _drop_speed[n]
		var tint := _drop_tint[n]
		_remove_drop(n)
		if hit and hit.collider is Ward:
			hit.collider.touched(hit.position, 0.3)
		if hit and (hit.collider is Bubble or hit.collider is SpellField):
			# It runs off to the side.
			add_drop(hit.position + hit.normal * 0.03, speed.slide(hit.normal) * 0.6 + hit.normal * 0.8, litres, tint)
		elif hit and hit.normal.y < 0.3 and to.y > -1.0:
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
		var left := Matter.current.catch_water(body, litres, null, tint)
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
	var east := _links[EAST]
	var west := _links[WEST]
	var south := _links[SOUTH]
	var north := _links[NORTH]
	var count := _depth.size()
	# 1. Water that can move finds out who its neighbours are.
	for n in count:
		if _depth[n] > FILM and (east[n] == UNKNOWN or west[n] == UNKNOWN or south[n] == UNKNOWN or north[n] == UNKNOWN):
			_meet_neighbours(n)
	east = _links[EAST]
	west = _links[WEST]
	south = _links[SOUTH]
	north = _links[NORTH]
	count = _depth.size()
	# 2. Each pipe speeds up with the difference between its two surfaces.
	var push := delta * 4.0 * GRAVITY
	for n in count:
		var here := _depth[n]
		var level := here + _ground[n]
		var other := east[n]
		if other >= 0:
			_flow_e[n] = _pipe(_flow_e[n], here, _depth[other], level - _depth[other] - _ground[other], push)
		other = south[n]
		if other >= 0:
			_flow_s[n] = _pipe(_flow_s[n], here, _depth[other], level - _depth[other] - _ground[other], push)
	if _is_mixed:
		_thicken()
	# 3. Nobody gives away more than they have.
	for n in count:
		var here := _depth[n]
		if here <= 0.0:
			continue
		var w := west[n]
		var u := north[n]
		var out := maxf(_flow_e[n], 0.0) + maxf(_flow_s[n], 0.0)
		if w >= 0:
			out += maxf(-_flow_e[w], 0.0)
		if u >= 0:
			out += maxf(-_flow_s[u], 0.0)
		var most := here * AREA / delta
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
		_carry_along(delta)
	# 4. Water arrives and leaves.
	for n in count:
		var gain := -_flow_e[n] - _flow_s[n]
		if west[n] >= 0:
			gain += _flow_e[west[n]]
		if north[n] >= 0:
			gain += _flow_s[north[n]]
		var depth := maxf(_depth[n] + gain * delta / AREA, 0.0)
		if depth > 0.0 and not _frozen.has(n) and not _staying.has(n):
			var gone := minf(depth, SOAK * delta)
			soaked += gone * AREA * 1000.0
			depth -= gone
		_depth[n] = depth
		if _is_mixed:
			_settle(n)
		if depth > FILM and (east[n] == FALLS or west[n] == FALLS or south[n] == FALLS or north[n] == FALLS):
			_fall(n, delta)


## Mud is slow, and stands in a heap that isn't too steep.
func _thicken() -> void:
	for n in _depth.size():
		if _flow_e[n] != 0.0:
			_flow_e[n] = _as_mud(_flow_e[n], n, _links[EAST][n])
		if _flow_s[n] != 0.0:
			_flow_s[n] = _as_mud(_flow_s[n], n, _links[SOUTH][n])


func _as_mud(flow: float, n: int, other: int) -> float:
	var giver := n if flow > 0.0 else other
	if other < 0 or _soil[giver] <= 0.0:
		return flow
	var thick := clampf(_soil[giver] / maxf(_depth[giver], 0.00001) * 1.6, 0.0, 1.0)
	var drop := absf(_depth[n] + _ground[n] - _depth[other] - _ground[other])
	return 0.0 if drop < STANDS * thick else flow * lerpf(1.0, THICK, thick)


## Ink and soil go where the water takes them.
func _carry_along(delta: float) -> void:
	var ink := _ink.duplicate()
	var soil := _soil.duplicate()
	var left := false
	for n in _depth.size():
		if _ink[n] > 0.0 or _soil[n] > 0.0:
			left = true
		for way: int in [EAST, SOUTH]:
			var flow := _flow_e[n] if way == EAST else _flow_s[n]
			var other := _links[way][n]
			if flow == 0.0 or other < 0:
				continue
			var giver := n if flow > 0.0 else other
			if _ink[giver] <= 0.0 and _soil[giver] <= 0.0:
				continue
			var taker := other if flow > 0.0 else n
			var share := clampf(absf(flow) * delta / AREA / maxf(_depth[giver], 0.00001), 0.0, 1.0)
			ink[giver] -= _ink[giver] * share
			ink[taker] += _ink[giver] * share
			soil[giver] -= _soil[giver] * share
			soil[taker] += _soil[giver] * share
	_ink = ink
	_soil = soil
	_is_mixed = left


func _pipe(flow: float, here: float, there: float, drop: float, push: float) -> float:
	var giver := here if drop > 0.0 else there
	flow = flow * FLOW_KEPT + push * minf(giver, 0.05) * drop
	if (flow > 0.0 and here < FILM) or (flow < 0.0 and there < FILM):
		return 0.0
	return flow


## Water runs over an edge and leaves as drops.
func _fall(n: int, delta: float) -> void:
	var tint := _tint(n)
	var lost := minf(_depth[n] - FILM, _depth[n] * sqrt(2.0 * GRAVITY * _depth[n]) * delta / SIDE) * (1.0 - 0.9 * minf(tint.y, 1.0))
	_depth[n] -= lost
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
	else:
		n = _free.pop_back()
		_where[n] = where
		_ground[n] = ground
	_index[where] = n
	return n


## Forgets squares that have dried out.
func _tidy() -> void:
	_staying.clear()
	for spot in _held:
		for where: Vector3i in _index:
			if _middle(_index[where]).distance_to(spot[0]) < float(spot[1]):
				_staying[_index[where]] = true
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
		for way in 4:
			var other := _links[way][n]
			if other >= 0:
				_links[way ^ 1][other] = UNKNOWN
			_links[way][n] = UNKNOWN
		if _links[WEST][n] >= 0:
			_flow_e[_links[WEST][n]] = 0.0
		_flow_e[n] = 0.0
		_flow_s[n] = 0.0
		_ink[n] = 0.0
		_soil[n] = 0.0
		_index.erase(where)
		_free.append(n)
	if _index.is_empty():
		_surface_mesh.clear_surfaces()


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
	if not _is_mixed:
		return Vector2.ZERO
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
	var points := PackedVector3Array()
	var depths := PackedVector2Array()
	var tints := PackedVector2Array()
	var order := PackedInt32Array()
	for where: Vector3i in _index:
		var n := _index[where]
		var wet := _depth[n] > 0.00003
		for way in 4:
			var other := _links[way][n]
			wet = wet or (other >= 0 and _depth[other] > FILM * 0.5)
		if not wet:
			continue
		var first := points.size()
		var stain := _stain(n)
		var ice_here := clampf(_frozen.get(n, 0.0) / THAWS_OVER, 0.0, 1.0)
		for corner: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
			var depth := _depth[n]
			var high := _ground[n]
			var ice := ice_here
			var ink := _ink[n]
			var soil := _soil[n]
			var met := 1
			for step: Vector2i in [Vector2i(corner.x, 0), Vector2i(0, corner.y), corner]:
				var other: int = _index.get(Vector3i(where.x + step.x, where.y, where.z + step.y), -1)
				if other >= 0:
					depth += _depth[other]
					high += _ground[other]
					ink += _ink[other]
					soil += _soil[other]
					ice += clampf(_frozen.get(other, 0.0) / THAWS_OVER, 0.0, 1.0)
					met += 1
			points.append(Vector3((where.x + 0.5 + corner.x * 0.5) * SIDE, (high + depth) / met + 0.008, (where.z + 0.5 + corner.y * 0.5) * SIDE))
			depths.append(Vector2(depth / 4.0, ice / met))
			tints.append(Vector2(ink, soil) / depth if depth > 0.0001 else stain)
		order.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	_surface_mesh.clear_surfaces()
	if points.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = depths
	arrays[Mesh.ARRAY_TEX_UV2] = tints
	arrays[Mesh.ARRAY_INDEX] = order
	_surface_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
