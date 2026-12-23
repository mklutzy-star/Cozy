class_name MushroomSteps
extends Left
## Brackets of mushroom that grow up a wall one after the other, each a little higher and
## further along than the one before. Whoever walks towards the next one hops onto it, and
## from the last onto the top of the wall if that is near enough. Each is solid only for
## feet that are above it, so nobody bumps their head. Fire shrivels them.

## No wall is further off than this, in metres.
const NEAR := 6.0
## How much higher and further along each is than the one before.
const RISE := 0.42
const ASIDE := 0.54
## How far a bracket reaches along the wall to each side, and out of it.
const WIDE := 0.36
const DEEP := 0.52
## Feet stand this far from the wall.
const STANDS := 0.33
const HEADROOM := 1.72
## The top of the wall is within a hop if it is no more than this over the last of them.
const OVER_THE_TOP := 1.0
## Fewer than this lead nowhere, and there are never more than `ALL`.
const FEW := 3
const ALL := 16
## Seconds that each takes to pop up, as mushrooms do.
const POPS := 0.3
## Seconds between one hop and the next, and how near to the foot of the first is near.
const RESTS := 0.05
const AT_FOOT := 0.85
const LOOKS := 24

static var _skin: StandardMaterial3D

## Where each of them is on the wall, and which way the wall faces there.
var places: Array[Dictionary] = []
## Where the last hop leads, or INF.
var over := Vector3.INF
var each := 0.15

var _bodies: Array[StaticBody3D] = []
var _open_to: Array[bool] = []
var _rested := 0.0


## Up the nearest wall that they can grow on. False if there is none.
static func grow_up(spot: Acts.Spot, with: Dictionary) -> bool:
	var from := Mushrooms.at_spot(spot.at)
	var many := mini(roundi((with.many as float) * Cards.step_of(spot.hard)), ALL)
	var way := _best_way(from.global_position if from else spot.at, many)
	if way.is_empty():
		spot.say("No wall is near", "These mushrooms grow up a wall that is no more than %d metres away." % roundi(NEAR))
		return false
	var steps := MushroomSteps.new()
	steps.what = "mushroom steps"
	steps.caster = spot.caster
	steps.places = way.places
	steps.over = way.over
	steps.each = with.each
	steps.position = way.places[0].at
	spot.world.add_child(steps)
	return true


# --- Where they can grow ----------------------------------------------------------------

## Looks all round for walls, and tries both ways up each. The nearest that leads somewhere
## is taken.
static func _best_way(from: Vector3, many: int) -> Dictionary:
	var walls: Array[Dictionary] = []
	for n in LOOKS:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * n / LOOKS)
		var hit := Matter.current.ray(from + Vector3.UP * 0.7, from + Vector3.UP * 0.7 + way * NEAR, Matter.GROUND)
		if hit and absf(hit.normal.y) < 0.2:
			walls.append(hit)
	walls.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return (one.position as Vector3).distance_squared_to(from) < (other.position as Vector3).distance_squared_to(from))
	var best := {}
	for wall in walls:
		var foot := _foot_at(wall.position, wall.normal)
		if foot == Vector3.INF:
			continue
		for side: float in [1.0, -1.0]:
			var way := _way_up(foot, wall.normal, side, many)
			if best.is_empty() or (way.places as Array).size() > (best.places as Array).size() + 1:
				best = way
	return best if best and (best.places as Array).size() >= FEW else {}


## The ground at the foot of a wall, or INF.
static func _foot_at(at: Vector3, normal: Vector3) -> Vector3:
	var out := at + _level(normal) * STANDS
	var under := Matter.current.ray(out, out + Vector3.DOWN * 2.0, Matter.GROUND)
	return Vector3(at.x, (under.position as Vector3).y, at.z) if under and under.normal.y > 0.6 else Vector3.INF


static func _level(normal: Vector3) -> Vector3:
	return Vector3(normal.x, 0.0, normal.z).normalized()


## Goes up from the foot of the wall, step by step, for as long as there is wall behind and
## room for whoever stands there. Where the wall ends to the side, it turns back.
static func _way_up(foot: Vector3, normal: Vector3, side: float, many: int) -> Dictionary:
	var found: Array[Dictionary] = []
	var at := foot + Vector3.UP * RISE
	var facing := _level(normal)
	var turned := false
	while found.size() < many:
		var place := _place_at(at, facing)
		if place.is_empty() and found and not turned:
			# Back the other way, over the one before the last.
			side = -side
			turned = true
			at += Vector3.UP.cross(facing) * side * ASIDE * 2.0
			place = _place_at(at, facing)
		if place.is_empty():
			break
		if found.size() > 0 and (found[-1].at as Vector3).distance_to(place.at) < RISE * 0.5:
			break
		turned = false
		found.append(place)
		facing = place.normal
		at = (place.at as Vector3) + Vector3.UP * RISE + Vector3.UP.cross(facing) * side * ASIDE
	return {places = found, over = _top_of(found[-1], at) if found else Vector3.INF}


## A bracket at this height, if the wall is there, about as far back as the last time, and
## nothing is in the way of whoever stands on it.
static func _place_at(at: Vector3, facing: Vector3) -> Dictionary:
	var hit := Matter.current.ray(at + facing * 0.75, at - facing * 0.35, Matter.GROUND)
	if hit.is_empty() or absf(hit.normal.y) > 0.25 or _level(hit.normal).dot(facing) < 0.7:
		return {}
	# It holds on over its whole width.
	var along := Vector3.UP.cross(facing)
	for side: float in [-0.24, 0.24]:
		var by := (hit.position as Vector3) + along * side
		var beside := Matter.current.ray(by + facing * 0.3, by - facing * 0.15, Matter.GROUND)
		if beside.is_empty():
			return {}
	var normal := _level(hit.normal)
	var stood := (hit.position as Vector3) + normal * STANDS
	if Matter.current.ray(stood + Vector3.UP * 0.12, stood + Vector3.UP * HEADROOM, Matter.GROUND | Matter.BIG):
		return {}
	return {at = hit.position, normal = normal}


## The top of the wall, or the roof, if a hop from the last one gets there. INF if not.
static func _top_of(last: Dictionary, next: Vector3) -> Vector3:
	var normal: Vector3 = last.normal
	for from: Vector3 in [Vector3(next.x, (last.at as Vector3).y, next.z), last.at as Vector3]:
		for back: float in [0.3, 0.55]:
			var above := from - normal * back + Vector3.UP * (OVER_THE_TOP + 0.3)
			var under := Matter.current.ray(above, above + Vector3.DOWN * (OVER_THE_TOP + 0.4), Matter.GROUND)
			if under and under.normal.y > 0.72 and Matter.current.ray(under.position + Vector3.UP * 0.1, under.position + Vector3.UP * HEADROOM, Matter.GROUND).is_empty():
				return under.position
	return Vector3.INF


# --- What stands there -----------------------------------------------------------------------

func most() -> int:
	return 4


func holds(at: Vector3) -> bool:
	return places.any(func(place: Dictionary) -> bool: return (place.at as Vector3).distance_to(at) < DEEP + 0.15)


func _begin() -> void:
	Matter.current.heated.connect(_on_heated)
	if caster:
		caster.landed.connect(_mind_feet)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(global_position)
	for n in places.size():
		_come_out(n, dice)


func _come_out(n: int, dice: RandomNumberGenerator) -> void:
	var at: Vector3 = places[n].at
	var normal: Vector3 = places[n].normal
	var turned := Basis.looking_at(-normal, Vector3.UP) * Basis(Vector3.UP, dice.randf_range(-0.08, 0.08)) * Basis(Vector3.BACK, dice.randf_range(-0.05, 0.05))
	# Small ones crowd round each of them, as they do on an old trunk.
	var those := [[at, dice.randf_range(0.95, 1.08), 0.0]]
	for small in 2:
		var side := 1.0 if small == 0 else -1.0
		those.append([at + turned.x * side * dice.randf_range(0.2, 0.4) + Vector3.DOWN * dice.randf_range(0.15, 0.24), dice.randf_range(0.28, 0.46), 0.12 + 0.07 * small])
	for one: Array in those:
		var bracket := MeshInstance3D.new()
		bracket.mesh = _bracket(dice.randf())
		bracket.material_override = _paint()
		bracket.top_level = true
		bracket.transform = Transform3D(turned.scaled(Vector3.ONE * 0.01), one[0] as Vector3)
		add_child(bracket)
		var comes := create_tween()
		comes.tween_interval(n * each + (one[2] as float) + 0.001)
		if one[2] == 0.0:
			comes.tween_callback(func() -> void: add_child(Flecks.burst("spores", at + normal * 0.2, 0.5, normal)))
		comes.tween_method(_pop.bind(bracket, turned, one[1]), 0.0, 4.0, POPS * 4.0)
	var body := StaticBody3D.new()
	body.collision_layer = Matter.GROUND
	body.collision_mask = 0
	body.top_level = true
	body.transform = Transform3D(turned, at)
	body.set_meta("tags", tags())
	body.set_meta("burns_by_itself", true)
	# Nobody is put back on it out of deep water: it may have gone by then.
	body.set_meta("passing", true)
	var hull := ConvexPolygonShape3D.new()
	hull.points = _solid()
	var shape := CollisionShape3D.new()
	shape.shape = hull
	body.add_child(shape)
	_bodies.append(body)
	_open_to.append(caster != null)
	if caster:
		body.add_collision_exception_with(caster)
	get_tree().create_timer(n * each + 0.1, false).timeout.connect(func() -> void:
		if not is_over and is_instance_valid(body) and not body.is_inside_tree():
			add_child(body))


## It shoots out a little too far, and sits.
func _pop(k: float, bracket: MeshInstance3D, turned: Basis, big: float) -> void:
	var out := maxf(1.0 - exp(-4.5 * k) * cos(5.5 * k), 0.02) * big
	bracket.basis = turned.scaled_local(Vector3(minf(out, big * 1.1), lerpf(big, out, 0.5), out))


func _on_heated(at: Vector3) -> void:
	if not is_over and holds(at):
		add_child(Flecks.burst("hit fire", at, 0.5))
		finish()


## They dry up one after the other, from the top down.
func _end() -> void:
	for body in _bodies:
		body.queue_free()
	_bodies.clear()
	var goes := create_tween().set_parallel()
	var count := 0
	for one in get_children():
		if one is MeshInstance3D:
			goes.tween_property(one, "scale", Vector3(0.3, 0.05, 0.02), 0.9).set_delay(0.03 * count).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			count += 1
	goes.chain().tween_callback(queue_free)


# --- Up and down --------------------------------------------------------------------------

## Where feet are when somebody stands on one of them.
func stand_on(n: int) -> Vector3:
	return (places[n].at as Vector3) + (places[n].normal as Vector3) * STANDS + Vector3.UP * 0.045


func _physics_process(delta: float) -> void:
	if is_over or caster == null or Matter.current.paused:
		return
	_mind_feet()
	_rested = _rested + delta if caster.is_on_floor() and not caster.is_hopping() else 0.0
	if _rested > RESTS and caster.wish.length() > 0.5 and not caster.aiming and not caster.pointing:
		_hop_on()


## Each is solid from above only.
func _mind_feet() -> void:
	for n in _bodies.size():
		var open := caster.global_position.y < (places[n].at as Vector3).y - 0.04 or caster.is_hopping()
		if open != _open_to[n]:
			_open_to[n] = open
			if open:
				_bodies[n].add_collision_exception_with(caster)
			else:
				_bodies[n].remove_collision_exception_with(caster)


## They hop to whichever is next the way that the thumb asks to go: up, down, onto the
## first from the ground, or from the last over the top.
func _hop_on() -> void:
	var on := _under_feet()
	if on == -1:
		var off := stand_on(0) - caster.global_position
		# Right under it they only have to walk at the wall.
		if off.y > -0.1 and off.y < RISE + 0.35 and Vector2(off.x, off.z).length() < AT_FOOT and (_is_that_way(off) or _is_that_way(-(places[0].normal as Vector3))):
			caster.hop_to(stand_on(0))
		elif over != Vector3.INF and caster.global_position.distance_to(over) < 0.7 and _is_that_way(stand_on(-1) - caster.global_position):
			caster.hop_to(stand_on(-1))
		return
	if on < places.size() - 1 and (_is_that_way(stand_on(on + 1) - stand_on(on)) or _is_that_way(-(places[on].normal as Vector3))):
		caster.hop_to(stand_on(on + 1))
	elif on == places.size() - 1 and over != Vector3.INF and _is_that_way(over - stand_on(on)):
		caster.hop_to(over + Vector3.UP * 0.02)
	elif on > 0 and _is_that_way(stand_on(on - 1) - stand_on(on)):
		caster.hop_to(stand_on(on - 1))


func _is_that_way(way: Vector3) -> bool:
	return Vector3(way.x, 0.0, way.z).normalized().dot(caster.wish.normalized()) > 0.55


## Which of them they stand on, or -1.
func _under_feet() -> int:
	for n in places.size():
		var off := caster.global_position - stand_on(n)
		if absf(off.y) < 0.12 and Vector2(off.x, off.z).length() < WIDE:
			return n
	return -1


# --- How they look ------------------------------------------------------------------------

static func _paint() -> StandardMaterial3D:
	if _skin == null:
		_skin = StandardMaterial3D.new()
		_skin.albedo_texture = load("res://magic/shelf.png")
		# As pale as they are, the sun would blow them out.
		_skin.albedo_color = Color(0.7, 0.68, 0.64)
		_skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_skin.roughness = 1.0
		_skin.metallic_specular = 0.0
	return _skin


## What is solid of one: half a disc.
static func _solid() -> PackedVector3Array:
	var points := PackedVector3Array()
	for n in 7:
		var turn := PI * n / 6.0
		for y: float in [0.03, -0.06]:
			points.append(Vector3(cos(turn) * WIDE, y, sin(turn) * DEEP))
	points.append(Vector3(0.0, -0.17, 0.02))
	return points


## Half a disc that grows out of the wall at z = 0, thick there and thin at its wavy rim. In
## the picture its left half is the bracket from above, and the right half its underside.
static func _bracket(dice: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	const SIDES := 9
	# [how far out, how high] from the middle of the top round to the middle of the underside.
	for ring: Vector2 in [Vector2(0.0, 0.05), Vector2(0.62, 0.052), Vector2(0.97, 0.02), Vector2(1.0, -0.012), Vector2(0.9, -0.045), Vector2(0.0, -0.19)]:
		var points := PackedVector3Array()
		for n in SIDES + 1:
			var turn := PI * n / SIDES
			var wave := 1.0 + 0.06 * sin(n * 2.3 + dice * 9.0) * ring.x
			points.append(Vector3(cos(turn) * WIDE * ring.x * wave, ring.y + 0.012 * sin(n * 1.7 + dice * 7.0) * ring.x, sin(turn) * DEEP * ring.x * wave))
		rings.append(points)
	for k in rings.size() - 1:
		tool.set_smooth_group(0 if k < 3 else 1)
		var under := k >= 3
		for n in SIDES:
			var corners: Array[Vector3] = [rings[k][n], rings[k + 1][n], rings[k + 1][n + 1], rings[k][n], rings[k + 1][n + 1], rings[k][n + 1]]
			for corner in corners:
				var flat := Vector2(corner.x / WIDE / 1.08, clampf(corner.z / DEEP / 1.08, 0.01, 0.99))
				tool.set_uv(Vector2((0.75 if under else 0.25) + flat.x * 0.24, flat.y))
				tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()
