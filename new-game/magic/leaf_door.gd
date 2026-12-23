class_name LeafDoor
extends Left
## A door of leaves in a living wall. It hangs in a way through the wall of a house, or in an
## arch that the living stone has grown into, and roots hold it on both sides. When the
## detective comes near, the leaves draw aside for them, and they hang down again behind
## them. It is there for good, until fire takes it or there are too many.

const TALL := 2.15
## It opens for somebody this near to either side, in metres.
const NEAR := 1.7
const OPENS_IN := 0.55
const SHUTS_IN := 0.8
## Nobody is held up any more once it is this far open.
const CLEAR := 0.3
const GROWS_IN := 0.9
## A leaf, and from one to the next across and down.
const LEAF := 0.47
const COLUMN := 0.215
const ROW := 0.225
## How far it hangs in front of the wall. A wall thicker than this has a curtain at both ends.
const HANGS := 0.06
const THICK := 0.9
## The arch: from the middle to its outer side, how high it is, and how deep.
const ARCH := Vector3(1.06, 2.72, 0.85)
const ARCH_SIDES := 16
## The way through it ends in a round top that starts at this height.
const SPRINGS := 1.62
const RISES_IN := 0.8
## Seconds from the first flame to the last leaf.
const BURNS := 1.3

static var _bark: StandardMaterial3D

## The way through a wall that it hangs in, or null if it has an arch of its own.
var hole: WallHole
## The living stone that grows into the arch.
var stone: Mound
var wide := 1.2

var _skin := ShaderMaterial.new()
var _roots := Node3D.new()
var _leaves := StaticBody3D.new()
var _arch: StaticBody3D
var _lining: StaticBody3D
var _lined: StandardMaterial3D
var _curtains: Array[Node] = []
var _is_ready := false
var _grown := 0.0
var _open := 0.0
var _swing := 0.0
var _swings := 0.0
var _was_near := false


## Opens the living wall that is there. One that has a door already flowers once more.
static func open_in(spot: Acts.Spot, with: Dictionary) -> bool:
	var there := Left.at_spot(spot.at, "living wall") as LeafDoor
	if there:
		there.rustle(1.0)
		return true
	var door := LeafDoor.new()
	door.what = "living wall"
	door.caster = spot.caster
	door.wide = with.wide
	door.high = TALL + 0.5
	var on := Mound.at_spot(spot.at)
	var grows := Growth.at_spot(spot.at)
	if on and on.what == "living wall":
		door.stone = on
		var way := spot.way if Vector2(spot.way.x, spot.way.z).length() > 0.1 else (spot.caster.facing() if spot.caster else Vector3.FORWARD)
		door.transform = Transform3D(Basis.looking_at(-Vector3(way.x, 0.0, way.z).normalized(), Vector3.UP), Vector3(on.position.x, on.top - on.tall, on.position.z))
	elif grows and grows.holds_wall and absf(grows.normal.y) < 0.5:
		door.hole = WallHole.find(spot.at if absf(spot.normal.y) < 0.5 else grows.global_position, grows.normal, door.wide)
		if door.hole.deep <= 0.0:
			spot.say("No door can open here", door.hole.why)
			door.free()
			return false
		door.transform = door.hole.place
	else:
		door.free()
		return false
	spot.world.add_child(door)
	return true


func _begin() -> void:
	reach = wide
	_skin.shader = load("res://magic/leaf_door.gdshader")
	_skin.set_shader_parameter("plants", load("res://magic/plants.png"))
	_skin.set_shader_parameter("foot", global_position)
	_skin.set_shader_parameter("across", global_basis.x)
	_skin.set_shader_parameter("half_wide", wide / 2.0)
	_skin.set_shader_parameter("wither", 0.0)
	_leaves.collision_layer = Matter.GROUND
	_leaves.collision_mask = 0
	_leaves.set_meta("tags", ["plant"])
	_leaves.set_meta("burns_by_itself", true)
	add_child(_leaves)
	add_child(_roots)
	Matter.current.heated.connect(_on_heated)
	if hole:
		_go_through()
	else:
		_become_an_arch()


func _exit_tree() -> void:
	super()
	if hole:
		WallHole.all.erase(hole)


func most() -> int:
	return 4


func holds(at: Vector3) -> bool:
	if hole:
		return hole.holds(at, 0.45)
	var there := to_local(at)
	return absf(there.x) < ARCH.x + 0.15 and absf(there.z) < ARCH.z / 2.0 + 0.3 and there.y > -0.4 and there.y < ARCH.y + 0.2


## How far it is from one end to the other.
func _deep() -> float:
	return hole.deep if hole else 0.0


# --- How it comes ----------------------------------------------------------------------------

## The leaves come down over the wall first, and what is behind them is cut away meanwhile.
func _go_through() -> void:
	for growth in Growth.around(global_position + Vector3.UP * 1.1, 0.4):
		growth.make_way(global_transform, AABB(Vector3(-wide / 2.0, -0.2, -0.6), Vector3(wide, hole.top() + 0.2, 1.2)))
	_lined = _like_the_wall()
	var frames: Array[Vector3] = [Vector3(0.0, 0.0, -HANGS), Vector3(0.0, hole.far_floor, hole.deep + HANGS)]
	_hang(frames if hole.deep > THICK else frames.slice(0, 1), frames)
	_grow_roots([Vector3(0.0, 0.0, -0.02), Vector3(0.0, hole.far_floor, hole.deep + 0.02)])
	_come_down(0.0)
	await hole.cut(_until_it_hides_the_wall)
	if is_over or not is_inside_tree():
		return
	_line()
	_is_ready = true


func _until_it_hides_the_wall() -> void:
	while is_inside_tree() and not is_over and _grown < 1.3:
		await get_tree().process_frame


## The stone sinks, and in its place an arch of the same comes up with the door in it.
func _become_an_arch() -> void:
	_arch = StaticBody3D.new()
	_arch.collision_layer = Matter.GROUND
	_arch.collision_mask = 0
	_arch.set_meta("tags", tags())
	var part := MeshInstance3D.new()
	part.mesh = _arch_mesh()
	part.material_override = stone.skin
	_arch.add_child(part)
	var shape := CollisionShape3D.new()
	var solid := ConcavePolygonShape3D.new()
	solid.set_faces(part.mesh.get_faces())
	solid.backface_collision = true
	shape.shape = solid
	_arch.add_child(shape)
	_arch.position.y = -ARCH.y - 0.3
	add_child(_arch)
	if caster:
		let_out(_arch, caster)
		caster.arm().shake(0.06)
	stone.sink()
	add_child(Flecks.burst("hit earth", global_position, 1.0))
	_dress_the_arch()
	var up := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	up.tween_property(_arch, "position:y", 0.0, RISES_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_come_down(RISES_IN * 0.7)
	await up.finished
	_is_ready = true


func _dress_the_arch() -> void:
	var faces: Array[Vector3] = [Vector3(0.0, 0.0, -ARCH.z / 2.0), Vector3(0.0, 0.0, ARCH.z / 2.0)]
	_hang([Vector3.ZERO], faces)
	_grow_roots(faces)


## Leaves come again on an arch that fire has left bare.
func grow_again() -> void:
	what = "living wall"
	_arch.set_meta("tags", tags())
	_wither_to(0.0)
	_dress_the_arch()
	_come_down(0.0)
	await get_tree().create_timer(GROWS_IN, false).timeout
	_is_ready = not is_over


func _come_down(after: float) -> void:
	_roots.scale.y = 0.01
	var comes := create_tween().set_parallel()
	comes.tween_property(_roots, "scale:y", 1.0, GROWS_IN * 0.8).set_delay(after).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	comes.tween_method(_grow_to, 0.0, 2.0, GROWS_IN * 1.4).set_delay(after)


func _grow_to(grown: float) -> void:
	_grown = grown
	_skin.set_shader_parameter("grown", grown)


func _wither_to(dry: float) -> void:
	_skin.set_shader_parameter("wither", dry)


# --- For whoever comes ------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if is_over or caster == null or Matter.current.paused:
		return
	var there := to_local(caster.global_position)
	var is_near := _is_ready and absf(there.x) < wide / 2.0 + 0.6 and there.z > -NEAR and there.z < _deep() + NEAR and there.y > -1.0 and there.y < TALL
	if is_near != _was_near:
		_was_near = is_near
		_swings += 2.2 if is_near else -1.6
		add_child(Flecks.burst("door leaves", global_transform * Vector3(0.0, 0.0, -HANGS if there.z < _deep() / 2.0 else _deep() + HANGS)))
	_open = move_toward(_open, 1.0 if is_near else 0.0, delta / (OPENS_IN if is_near else SHUTS_IN))
	for blocker in _leaves.get_children():
		(blocker as CollisionShape3D).disabled = _open > CLEAR
	# It swings like anything that hangs, and goes along with whoever brushes past.
	if absf(there.x) < wide / 2.0 and there.z > -0.5 and there.z < _deep() + 0.5:
		_swings += caster.velocity.dot(global_basis.z) * delta * 3.0
	_swings += (-_swing * 42.0 - _swings * 3.2) * delta
	_swing += _swings * delta
	_skin.set_shader_parameter("open", _open)
	_skin.set_shader_parameter("swing", global_basis.z * clampf(_swing, -0.35, 0.35))


## Its leaves stir, as if somebody had touched them.
func rustle(hard: float) -> void:
	_swings += hard
	add_child(Flecks.burst("door leaves", global_transform * Vector3(0.0, 0.0, -HANGS)))


# --- How it goes ---------------------------------------------------------------------------------

## Dry leaves go up at once, and with them what held the way open. An arch stays, bare.
func _on_heated(at: Vector3) -> void:
	if is_over or not _is_ready or not holds(at):
		return
	_is_ready = false
	for n in 7:
		_burn_at(Vector3(randf_range(-0.45, 0.45) * wide, 0.25 + 0.27 * n, -HANGS), 0.1 * n)
	if hole:
		finish()
		return
	what = "bare stones"
	_arch.set_meta("tags", tags() + ["heap"])
	_lose_leaves()


func _burn_at(at: Vector3, wait: float) -> void:
	await get_tree().create_timer(wait, false).timeout
	var flame := Flame.new()
	flame.shines = false
	flame.warms = false
	flame.tall = randf_range(0.4, 0.7)
	flame.position = at
	add_child(flame)
	flame.flare(0.2)
	await get_tree().create_timer(BURNS - wait * 0.6, false).timeout
	flame.die_down(0.35)


## The leaves go dry and curl up, and the roots after them.
func _lose_leaves() -> void:
	for blocker in _leaves.get_children():
		blocker.queue_free()
	var goes := create_tween().set_parallel()
	goes.tween_method(_wither_to, 0.0, 1.0, BURNS)
	goes.tween_method(_grow_to, 2.0, 0.0, BURNS * 0.5).set_delay(BURNS * 0.6)
	goes.tween_property(_roots, "scale:y", 0.01, 0.7).set_delay(BURNS * 0.6)
	await goes.finished
	for part in _curtains + _roots.get_children():
		part.queue_free()
	_curtains.clear()


func _end() -> void:
	_is_ready = false
	if _curtains:
		await _lose_leaves()
	if hole:
		await _shut_the_wall()
	elif _arch:
		var down := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		down.tween_property(_arch, "position:y", -ARCH.y - 0.3, 1.2).set_trans(Tween.TRANS_SINE)
		await down.finished
	queue_free()


## The wall comes together again, and waits for whoever is in it.
func _shut_the_wall() -> void:
	while _is_someone_inside():
		await get_tree().physics_frame
	await hole.mend()
	for n in 4:
		Matter.current.puff(global_transform * Vector3(randf_range(-0.5, 0.5) * wide, TALL * (n + 0.5) / 4.0, -0.15), Color("c2b59c"), 0.3)
	if caster and caster.global_position.distance_to(global_position) < 12.0:
		caster.arm().shake(0.07)


func _is_someone_inside() -> bool:
	if caster and hole.holds(caster.global_position, 0.6):
		return true
	return Matter.current.things.any(func(thing: Thing) -> bool: return thing.is_inside_tree() and not thing.freeze and hole.holds(thing.global_position, 0.5))


# --- The leaves -----------------------------------------------------------------------------

## A curtain at each of these places, and plants round each of those.
func _hang(ends: Array[Vector3], frames: Array[Vector3]) -> void:
	var places: Array[Transform3D] = []
	var customs: Array[Color] = []
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(global_position)
	for end in ends:
		_add_curtain(end, -1.0 if end.z <= 0.0 else 1.0, places, customs, dice)
		var blocker := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(wide, TALL, 0.12)
		blocker.shape = box
		blocker.position = end + Vector3.UP * TALL / 2.0
		_leaves.add_child(blocker)
	for frame in frames:
		_add_wreath(frame, -1.0 if frame.z <= 0.0 else 1.0, places, customs, dice)
	if _arch:
		_add_crown(places, customs, dice)
	var part := Growth.cards(places, customs, _skin, false)
	part.custom_aabb = AABB(Vector3(-1.5, -0.5, -0.9), Vector3(3.0, 4.2, _deep() + 1.8))
	add_child(part)
	_curtains.append(part)


## Rows of big leaves, each hanging over the next. The upper ones are further out.
func _add_curtain(end: Vector3, out: float, places: Array[Transform3D], customs: Array[Color], dice: RandomNumberGenerator) -> void:
	var rows := roundi((TALL - LEAF * 0.8) / ROW) + 1
	var columns := ceili(wide / COLUMN)
	for row in rows:
		var y := TALL + 0.06 - row * ROW
		for column in columns + row % 2:
			var x := (column + (0.0 if row % 2 else 0.5)) * wide / columns - wide / 2.0
			var at := end + Vector3(clampf(x, -wide / 2.0 + 0.04, wide / 2.0 - 0.04) + dice.randf_range(-0.025, 0.025), y + dice.randf_range(-0.03, 0.03), out * (0.05 - 0.011 * row + dice.randf_range(-0.006, 0.006)))
			_add_leaf(Growth.BEAN_LEAF, at, LEAF * dice.randf_range(0.88, 1.12), dice.randf_range(-0.22, 0.22), out, (TALL - y) / TALL, true, places, customs, dice)
	for n in 6:
		# A few trailing plants with flowers hang between them.
		var at := end + Vector3(dice.randf_range(-0.42, 0.42) * wide, dice.randf_range(1.0, TALL), out * 0.075)
		_add_leaf(Growth.TRAIL, at, dice.randf_range(0.45, 0.65), dice.randf_range(-0.15, 0.15), out, (TALL - at.y) / TALL, true, places, customs, dice)


## What grows round the frame, over the roots.
func _add_wreath(end: Vector3, out: float, places: Array[Transform3D], customs: Array[Color], dice: RandomNumberGenerator) -> void:
	var half := wide / 2.0
	for side: float in [-1.0, 1.0]:
		for n in 6:
			var y := 0.55 + 0.33 * n
			_add_leaf(Growth.TRAIL, end + Vector3(side * (half + dice.randf_range(0.1, 0.22)), y, out * dice.randf_range(0.06, 0.12)), dice.randf_range(0.42, 0.6), side * dice.randf_range(-0.1, 0.4), out, 1.0 - y / TALL, false, places, customs, dice)
		_add_plant(Growth.FERN, end + Vector3(side * (half + 0.14), -0.02, out * 0.14), 0.62, side * -0.25, 0.9, places, customs, dice)
		_add_plant(Growth.THRIFT, end + Vector3(side * (half + 0.27), -0.02, out * 0.2), 0.36, side * -0.1, 0.95, places, customs, dice)
		_add_plant(Growth.TWIG, end + Vector3(side * (half + 0.06), TALL - 0.12, out * 0.1), 0.5, side * -0.7, 0.15, places, customs, dice)
	for n in 7:
		var x := lerpf(-half, half, n / 6.0)
		_add_leaf(Growth.TRAIL, end + Vector3(x, TALL + 0.2 + dice.randf_range(-0.04, 0.08), out * dice.randf_range(0.08, 0.14)), dice.randf_range(0.4, 0.56), dice.randf_range(-0.3, 0.3), out, 0.0, false, places, customs, dice)
	for x: float in [-0.3, 0.05, 0.36]:
		_add_plant(Growth.TWIG, end + Vector3(x * wide, TALL + 0.1, out * 0.12), dice.randf_range(0.4, 0.52), -x, 0.05, places, customs, dice)


## What grows on top of an arch.
func _add_crown(places: Array[Transform3D], customs: Array[Color], dice: RandomNumberGenerator) -> void:
	for n in 34:
		var turn := PI * (0.06 + 0.88 * (n + dice.randf_range(-0.4, 0.4)) / 33.0)
		var on := _on_crown(turn) * 0.985
		var cell: int = [Growth.GRASS, Growth.FERN, Growth.GRASS, Growth.BLUEBELL, Growth.DAISY, Growth.FERN, Growth.THRIFT][n % 7]
		var tall: float = {Growth.GRASS: 0.4, Growth.FERN: 0.48, Growth.BLUEBELL: 0.46, Growth.DAISY: 0.38, Growth.THRIFT: 0.34}[cell] * dice.randf_range(0.85, 1.15)
		var at := Vector3(on.x, on.y, dice.randf_range(-0.36, 0.36) * ARCH.z)
		var leans := Basis(Vector3.BACK, (turn - PI / 2.0) * 0.45) * Basis(Vector3.UP, dice.randf_range(-0.9, 0.9))
		places.append(Transform3D(leans.scaled_local(Vector3(tall * (0.5 if cell < Growth.TALL_CELLS else 1.0), tall, 1.0)), at))
		customs.append(Color(cell, 0.0, 0.0, dice.randf()))
	for side: float in [-1.0, 1.0]:
		# Ivy hangs down over its shoulders.
		for n in 5:
			var on := _on_crown(PI / 2.0 - side * (0.35 + 0.26 * n))
			for out: float in [-1.0, 1.0]:
				_add_leaf(Growth.TRAIL, Vector3(on.x * 0.97, on.y - 0.02, out * (ARCH.z * 0.45 + 0.05)), dice.randf_range(0.5, 0.72), side * dice.randf_range(-0.15, 0.3), out, 0.1 + 0.1 * n, false, places, customs, dice)


## Where its outer side is, this far round from its right foot.
func _on_crown(turn: float) -> Vector2:
	return Vector2(cos(turn) * (ARCH.x - 0.05), SPRINGS + 0.1 + sin(turn) * (ARCH.y - SPRINGS - 0.1))


## One that hangs from this place.
func _add_leaf(cell: int, at: Vector3, tall: float, roll: float, out: float, down: float, moves: bool, places: Array[Transform3D], customs: Array[Color], dice: RandomNumberGenerator) -> void:
	# Its tip stands out a little, so that it lies over the one below.
	var turned := Basis(Vector3.BACK, PI + roll) * Basis(Vector3.RIGHT, -0.13 * out)
	places.append(Transform3D(turned.scaled_local(Vector3(tall * (0.98 if cell == Growth.BEAN_LEAF else 1.0), tall, 1.0)), at))
	customs.append(Color(cell, clampf(down, 0.0, 1.0), 1.0 if moves else 0.0, dice.randf()))


## One that stands there.
func _add_plant(cell: int, at: Vector3, tall: float, roll: float, down: float, places: Array[Transform3D], customs: Array[Color], dice: RandomNumberGenerator) -> void:
	var across := tall * (0.5 if cell < Growth.TALL_CELLS else 1.0)
	places.append(Transform3D(Basis(Vector3.BACK, roll).scaled_local(Vector3(across, tall, 1.0)), at))
	customs.append(Color(cell, down, 0.0, dice.randf()))


# --- The roots -----------------------------------------------------------------------------

## They come out of the ground on both sides, wind up, and meet over the top.
func _grow_roots(ends: Array[Vector3]) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for end in ends:
		var out := -1.0 if end.z <= 0.0 else 1.0
		for side: float in [-1.0, 1.0]:
			_add_root(tool, end, side, out, 0.085, 0.0)
			_add_root(tool, end, side, out, 0.05, PI)
	tool.generate_normals()
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.material_override = _root_skin()
	_roots.add_child(part)


func _add_root(tool: SurfaceTool, end: Vector3, side: float, out: float, thick: float, phase: float) -> void:
	const STEPS := 13
	const SIDES := 6
	var half := wide / 2.0 + 0.045
	var points: Array[Vector3] = []
	var radii: Array[float] = []
	for n in STEPS:
		var t := n / float(STEPS - 1)
		# Up the post for the first two thirds, and then over the lintel.
		var up := clampf(t / 0.68, 0.0, 1.0)
		var over := clampf((t - 0.62) / 0.38, 0.0, 1.0)
		var winds := phase + t * 9.0
		var at := Vector3(side * (half - over * over * half * 1.35), up * (TALL + 0.02) + sin(over * PI * 0.55) * 0.14 - 0.2 * (1.0 - up), 0.0)
		at += Vector3(cos(winds) * 0.045 * (1.0 - over * 0.4), cos(winds) * 0.03 * over, out * (0.02 + 0.045 * sin(winds)))
		if n == 0:
			at += Vector3(side * 0.12, 0.0, out * 0.08)
		points.append(end + at)
		radii.append(thick * lerpf(1.25, 0.42, t))
	var along := 0.0
	for n in STEPS - 1:
		var next := along + points[n].distance_to(points[n + 1])
		for k in SIDES:
			var corners: Array[Array] = [[n, k, along], [n + 1, k + 1, next], [n + 1, k, next], [n, k, along], [n, k + 1, along], [n + 1, k + 1, next]]
			for corner in corners:
				var here: int = corner[0]
				var ahead := (points[mini(here + 1, STEPS - 1)] - points[maxi(here - 1, 0)]).normalized()
				var right := ahead.cross(Vector3.BACK).normalized()
				var turn := TAU * (corner[1] as int) / SIDES
				tool.set_smooth_group(0)
				tool.set_uv(Vector2((corner[1] as int) / float(SIDES), (corner[2] as float) * 1.9))
				tool.add_vertex(points[here] + (right * cos(turn) + ahead.cross(right) * sin(turn)) * radii[here])
		along = next


static func _root_skin() -> StandardMaterial3D:
	if _bark == null:
		_bark = StandardMaterial3D.new()
		_bark.albedo_texture = load("res://magic/root.png")
		_bark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_bark.roughness = 1.0
		_bark.metallic_specular = 0.0
	return _bark


# --- The way through a wall --------------------------------------------------------------------

## Paint that matches the wall round the hole.
func _like_the_wall() -> StandardMaterial3D:
	var spots := PackedVector3Array()
	for side: float in [-0.6, 0.0, 0.6]:
		for y: float in [0.5, 1.2, 1.9]:
			spots.append(global_transform * Vector3(side, y, 0.0))
	var skin := Surface.matching(Matter.current.buildings(), spots, -global_basis.z.normalized())
	return skin if skin else StandardMaterial3D.new()


## Sides and a top like the wall, and a floor like the ground in front of it. The floor slopes
## if one side is higher, and then it runs on a little past the wall, so that it can be walked.
func _line() -> void:
	var half := wide / 2.0
	var deep := hole.deep
	var far := hole.far_floor
	var apron := maxf(0.05, absf(far) / WallHole.SLOPE - deep)
	var start := -apron if far >= 0.0 else -0.05
	var end := deep + 0.05 if far >= 0.0 else deep + apron
	var bottom := 0.015
	var top := far + 0.015
	var slope := far / (end - start)
	# It carries on into the ground, which may fall away there.
	if slope > 0.15:
		start -= 1.0
		bottom -= slope
	elif slope < -0.15:
		end += 1.0
		top += slope
	var ceiling := hole.top()
	var low := minf(far, 0.0)
	_lining = StaticBody3D.new()
	_lining.collision_layer = Matter.GROUND
	_lining.collision_mask = 0
	_lining.set_meta("tags", ["stone"])
	_add_lining([[Vector3(-half, bottom, start), Vector3(half, bottom, start), Vector3(half, top, end), Vector3(-half, top, end)]], Matter.current.floor_skin(global_transform * Vector3(0.0, 0.1, -0.35)))
	var near: Array[Vector3] = [Vector3(half, low, -0.03), Vector3(half, ceiling, -0.03), Vector3(-half, ceiling, -0.03), Vector3(-half, low, -0.03)]
	var round_it: Array[Array] = []
	for n in 3:
		round_it.append([near[n], near[n + 1], near[n + 1] + Vector3.BACK * (deep + 0.06), near[n] + Vector3.BACK * (deep + 0.06)])
	_add_lining(round_it, _lined)
	add_child(_lining)


## Sides of four corners that are seen and solid. Their picture lies flat on them, a metre of
## it to a metre.
func _add_lining(sides: Array[Array], skin: Material) -> void:
	var faces := PackedVector3Array()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for side in sides:
		for n: int in [0, 1, 2, 0, 2, 3]:
			var corner: Vector3 = side[n]
			faces.append(corner)
			tool.set_uv(Vector2(corner.x + corner.y, corner.z))
			tool.add_vertex(corner)
	tool.generate_normals()
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.material_override = skin
	_lining.add_child(part)
	var shape := CollisionShape3D.new()
	var solid := ConcavePolygonShape3D.new()
	solid.set_faces(faces)
	solid.backface_collision = true
	shape.shape = solid
	_lining.add_child(shape)


# --- The arch ---------------------------------------------------------------------------------

## A rough arch, a little wider at its feet. It goes far enough into the ground for a slope.
func _arch_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var half := wide / 2.0
	var inner: Array[Vector2] = []
	var outer: Array[Vector2] = []
	for n in ARCH_SIDES + 1:
		var t := n / float(ARCH_SIDES)
		var rough := 0.055 * sin(n * 2.7) + 0.03 * sin(n * 5.1)
		if t < 0.25 or t > 0.75:
			# The posts.
			var side := -1.0 if t < 0.5 else 1.0
			var up := t / 0.25 if t < 0.5 else (1.0 - t) / 0.25
			var y := lerpf(-0.5, SPRINGS, up)
			inner.append(Vector2(side * half, y))
			outer.append(Vector2(side * (lerpf(ARCH.x + 0.1, ARCH.x - 0.05, up) + rough), y + 0.1 * up))
		else:
			var turn := PI * (1.0 - (t - 0.25) / 0.5)
			inner.append(Vector2(cos(turn) * half, SPRINGS + sin(turn) * (TALL + 0.08 - SPRINGS)))
			outer.append(Vector2(cos(turn) * (ARCH.x - 0.05 + rough), SPRINGS + 0.1 + sin(turn) * (ARCH.y - SPRINGS - 0.1 + rough)))
	for n in ARCH_SIDES:
		var deep := ARCH.z / 2.0
		var i := inner[n]
		var j := inner[n + 1]
		var o := outer[n]
		var p := outer[n + 1]
		var d := deep * (1.0 + 0.1 * sin(n * 3.3))
		var e := deep * (1.0 + 0.1 * sin((n + 1) * 3.3))
		# Its near side, its far side, the way through, and the outside, which is a little narrower.
		_add_side(tool, [Vector3(i.x, i.y, -deep), Vector3(o.x, o.y, -d * 0.86), Vector3(p.x, p.y, -e * 0.86), Vector3(j.x, j.y, -deep)], Vector3.FORWARD)
		_add_side(tool, [Vector3(i.x, i.y, deep), Vector3(o.x, o.y, d * 0.86), Vector3(p.x, p.y, e * 0.86), Vector3(j.x, j.y, deep)], Vector3.BACK)
		var middle := (i + j) / 2.0 - Vector2(0.0, SPRINGS * 0.7)
		_add_side(tool, [Vector3(i.x, i.y, -deep), Vector3(j.x, j.y, -deep), Vector3(j.x, j.y, deep), Vector3(i.x, i.y, deep)], -Vector3(middle.x, middle.y, 0.0))
		_add_side(tool, [Vector3(o.x, o.y, -d * 0.86), Vector3(p.x, p.y, -e * 0.86), Vector3(p.x, p.y, e * 0.86), Vector3(o.x, o.y, d * 0.86)], Vector3(middle.x, middle.y, 0.0))
	tool.generate_normals()
	return tool.commit()


## A side of four corners that faces this way.
static func _add_side(tool: SurfaceTool, corners: Array[Vector3], way: Vector3) -> void:
	var normal := Plane(corners[0], corners[1], corners[2]).normal
	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	if normal.dot(way) < 0.0:
		order.reverse()
	for n in order:
		var corner := corners[n]
		# Folded out flat, as the ground under it is painted.
		tool.set_uv(Vector2(corner.x, corner.y) if absf(way.z) > 0.5 else Vector2(corner.z, corner.y + corner.x))
		tool.add_vertex(corner)
