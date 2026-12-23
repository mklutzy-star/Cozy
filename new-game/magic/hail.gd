class_name Hail
extends Left
## Lumps of ice as big as fists that fall out of a storm. Each comes down on something real: it
## bounces, knocks loose things about, splits slates, and then it lies there until it has
## melted. What it broke stays broken. See docs/research/leftovers.md.

## Seconds from the first lump to the last, and how long the cloud goes on after that.
const FALLS_FOR := 2.6
const CLEARS := 0.5
## Metres a second that a lump comes down at. In truth one of this size does 20 or more.
const FALLS := 12.0
const GRAVITY := 9.8
## What it keeps of its speed when it bounces, and how often it does.
const BOUNCES := 0.3
const TIMES := 2
## How big one is, in metres, and how much it weighs, in kilos.
const SIZE := Vector2(0.075, 0.125)
const WEIGHS := 0.45
## None comes nearer to the detective than this.
const CLEAR := 0.7
## Seconds that they lie there, and that one takes to melt. Each leaves so many litres.
const LIES := 22.0
const MELTS_IN := 4.0
const LEAVES := 0.12
const LOOKS_EVERY := 0.4


## One of them, and where it has got to.
class Lump:
	extends RefCounted
	var at := Vector3.ZERO
	var speed := Vector3.ZERO
	var turned := Basis.IDENTITY
	var spins := Vector3.ZERO
	var size := 0.1
	## Seconds until it falls, how often it has hit something, and whether it lies still.
	var waits := 0.0
	var hits := 0
	var is_down := false
	## How much of it has melted, from 0 to 1.
	var melted := 0.0


var many := 24
## What happens there once they are down.
var then := "ice"
var long := 1.0
var big := 1.0

var _lumps: Array[Lump] = []
var _many: MultiMesh
var _sky: Flecks
var _age := 0.0
var _since := 0.0
var _is_cold := false
## Seconds since something hot came to it. It melts at once then.
var _hurries := 1.0


static func fall(spot: Acts.Spot, with: Dictionary) -> bool:
	var ground := spot.below(9.0)
	if ground.is_empty() and not spot.is_open_water():
		return false
	var hail := Hail.new()
	hail.what = "hail"
	hail.many = roundi(with.many as float)
	hail.then = with.then
	hail.reach = maxf(with.reach, 0.8)
	hail.high = 0.6
	hail.caster = spot.caster
	hail.long = spot.long
	hail.big = spot.big_of("hail")
	hail.position = ground.position if ground else spot.at
	spot.world.add_child(hail)
	return true


func most() -> int:
	return 3


func _begin() -> void:
	_sky = Flecks.lasting("hail", global_position, big, Cloud.WIND)
	add_child(_sky)
	_many = MultiMesh.new()
	_many.transform_format = MultiMesh.TRANSFORM_3D
	_many.mesh = _mesh()
	_many.instance_count = many
	var part := MultiMeshInstance3D.new()
	part.multimesh = _many
	part.material_override = Crystal.paint()
	part.top_level = true
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(part)
	part.global_transform = Transform3D.IDENTITY
	part.custom_aabb = AABB(global_position - Vector3.ONE * 5.0, Vector3.ONE * 10.0)
	for n in many:
		var lump := Lump.new()
		lump.waits = FALLS_FOR * (n + randf()) / many
		lump.size = randf_range(SIZE.x, SIZE.y)
		lump.turned = Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU)
		lump.spins = Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
		lump.at = _somewhere()
		lump.speed = Vector3(randf_range(-0.8, 0.8), -FALLS, randf_range(-0.8, 0.8))
		_lumps.append(lump)
	_draw()
	Matter.current.heated.connect(_on_heated)


## A place under the cloud, not on the detective.
func _somewhere() -> Vector3:
	var at := global_position
	for attempt in 8:
		var out := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * reach
		at = global_position + Vector3(out.x, 0.0, out.y)
		if caster == null or Vector2(at.x - caster.global_position.x, at.z - caster.global_position.z).length() > CLEAR:
			break
	var roof := Matter.current.ray(at + Vector3.UP * 0.3, at + Vector3.UP * (Cloud.HANGS + 0.4), Matter.GROUND)
	return (roof.position as Vector3) + Vector3.DOWN * 0.15 if roof else at + Vector3.UP * (Cloud.HANGS + 0.2)


func _physics_process(delta: float) -> void:
	if Matter.current.paused or is_over:
		return
	_age += delta
	if _sky and _age > FALLS_FOR + CLEARS:
		_sky.finish()
		_sky = null
	if not _is_cold and _age > FALLS_FOR * 0.5:
		_is_cold = true
		_chill()
	var moves := false
	for lump in _lumps:
		if lump.is_down:
			continue
		moves = true
		lump.waits -= delta
		if lump.waits < 0.0:
			_fall_on(lump, delta)
	_since += delta
	if _since > LOOKS_EVERY:
		_since = 0.0
		if Matter.current.warmth_at(global_position) > Crystal.TOO_WARM:
			_hurries = 6.0
	if _age > LIES * long or _hurries > 1.0:
		moves = true
		_melt(delta * _hurries)
	if moves:
		_draw()


func _fall_on(lump: Lump, delta: float) -> void:
	var before := lump.at
	lump.speed.y -= GRAVITY * delta
	lump.at += lump.speed * delta
	lump.turned = Basis.from_euler(lump.spins * delta) * lump.turned
	var matter := Matter.current
	var down := lump.speed.normalized() * lump.size * 0.4
	var hit := matter.ray(before, lump.at + down, Matter.GROUND | Matter.BIG | Matter.SMALL)
	if hit.is_empty():
		if lump.at.y < maxf(matter.water_top(lump.at), global_position.y - 6.0):
			# It has gone into deep water.
			lump.is_down = true
			lump.melted = 1.0
			add_child(Flecks.burst("hit water", lump.at, 0.25))
		return
	lump.at = (hit.position as Vector3) - down
	var hard := lump.speed.length()
	if lump.hits == 0:
		_knock(hit, lump, hard)
	lump.hits += 1
	var normal: Vector3 = hit.normal
	lump.speed = lump.speed.bounce(normal) * BOUNCES + Vector3(randf_range(-0.7, 0.7), 0.0, randf_range(-0.7, 0.7))
	lump.spins *= 0.6
	if lump.hits > TIMES and normal.y > 0.6 or lump.hits > TIMES * 3:
		lump.is_down = true
		lump.at.y = hit.position.y + lump.size * 0.32


## What the first blow does to what it lands on.
func _knock(hit: Dictionary, lump: Lump, hard: float) -> void:
	add_child(Flecks.burst("chips", hit.position, 1.0))
	var thing := hit.collider as Thing
	if thing:
		thing.sleeping = false
		thing.apply_impulse(lump.speed * WEIGHS, (hit.position as Vector3) - thing.global_position)
		thing.chill()
	elif Reactions.takes({do = "break", what = "slates"}, Matter.current.tags_on(hit)) and hard > FALLS * 0.5:
		add_child(Flecks.burst("splits", hit.position, 0.5, hit.normal))


## Fires go out under it, water there gets its first ice, and frost lies on the ground.
func _chill() -> void:
	var spot := Acts.Spot.new()
	spot.world = get_parent()
	spot.caster = caster
	spot.long = long
	spot.put(Matter.current.ray(global_position + Vector3.UP * 0.6, global_position + Vector3.DOWN * 1.5, Matter.GROUND), global_position)
	spot.reach = reach * 0.6
	Acts.then(then, spot)
	for growth in Growth.around(global_position, reach * 0.4):
		growth.beat_down()


func _on_heated(at: Vector3) -> void:
	if at.distance_to(global_position) < reach + 0.5:
		_hurries = 6.0


## They get smaller, one before the other, and leave a little water each.
func _melt(seconds: float) -> void:
	var left := 0
	for n in _lumps.size():
		var lump := _lumps[n]
		if lump.melted >= 1.0 or not lump.is_down:
			left += int(not lump.is_down)
			continue
		lump.melted += seconds / MELTS_IN * (0.6 + 0.8 * fmod(n * 0.37, 1.0))
		if lump.melted >= 1.0:
			Matter.current.water.add_drop(lump.at + Vector3.UP * 0.03, Vector3.ZERO, LEAVES)
		else:
			left += 1
	if left == 0:
		finish()


func _draw() -> void:
	for n in _lumps.size():
		var lump := _lumps[n]
		var size := lump.size * (1.0 - clampf(lump.melted, 0.0, 1.0)) if lump.waits < 0.0 else 0.0
		_many.set_instance_transform(n, Transform3D(lump.turned.scaled_local(Vector3.ONE * maxf(size, 0.0001)), lump.at))


## A lump with knobs all over it, one metre across. Ice that froze slowly is clear and darker,
## and what froze at once is white, so each side of it is another tone.
static func _mesh() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var rings: Array[Array] = []
	for k in 5:
		var up := cos(PI * k / 4.0)
		var ring: Array[Vector3] = []
		for n in 7:
			var turn := TAU * (n + 0.5 * (k % 2)) / 7.0
			ring.append(Vector3(cos(turn) * sin(PI * k / 4.0), up, sin(turn) * sin(PI * k / 4.0)) * 0.5 * (dice.randf_range(0.78, 1.12) if k % 4 else 0.95))
		rings.append(ring)
	var tones := FleckRecipes.TONES.ice as Array
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for k in 4:
		for n in 7:
			var next := (n + 1) % 7
			tool.set_color(Color(tones[1] as String).lerp(Color(tones[3] as String), dice.randf()))
			for corner: Vector3 in [rings[k][n], rings[k][next], rings[k + 1][n], rings[k][next], rings[k + 1][next], rings[k + 1][n]]:
				tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()


## It is all water: nothing of it is left to see.
func _end() -> void:
	if _sky:
		_sky.finish()
	for lump in _lumps:
		if lump.melted < 1.0 and lump.is_down:
			Matter.current.water.add_drop(lump.at + Vector3.UP * 0.03, Vector3.ZERO, LEAVES)
			lump.melted = 1.0
	_draw()
	create_tween().tween_callback(queue_free).set_delay(2.0)
