class_name Beanstalk
extends Node3D
## A beanstalk to climb, or to stand on while it grows. It leans to the top of a
## wall beside it, drinks the water at its foot to grow taller, and burns.

const TALL := 7.0
const TALLEST := 15.0
const SHORTEST := 2.2
## Headroom for whoever stands at the top.
const HEADROOM := 1.95
const GROWS_IN := 2.3
const STAYS := 90.0
const WITHERS_FOR := 9.0
## The big leaves at the top, which carry a person.
const CROWN := 1.0
const STEM_WIDE := 0.24
## How near to be to take hold, and how far from its middle a climber hangs.
const HOLD := 0.66
const HANGS := 0.43
## A climber's hips, over their feet.
const HIPS := 0.9
## How far below the top a climber's feet are when they reach over the leaves.
const REACHES := 1.35
## Metres a second that fire runs along it.
const BURNS := 2.6
const MOST := 3
## It burns through this far up, and a stump is left below that.
const BURNS_AT := 0.34
## How fast it goes over: so many radians for each second twice over, and three times over.
const TOPPLES := Vector2(0.9, 1.3)
## Where it lies it carries whoever walks along it on this much, in metres.
const BRIDGE := 0.8
## How thick it is, for where it comes to lie.
const LIES_AT := 0.14
## Seconds that it takes to rot away.
const ROTS_IN := 5.0
## It would rather fall aside than against a wall: these turns from where it is sent are
## tried, in degrees, until one of them lets it get so far over.
const ASIDE: Array[float] = [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 115.0, -115.0]
const FAR_OVER := 1.1

static var all: Array[Beanstalk] = []
static var _stems: ArrayMesh
static var _leaf: ArrayMesh
static var _card: ArrayMesh
static var _top: ArrayMesh

var player: Player
var spell: LastingSpell
## How tall it is now, and how tall it wants to be.
var up := 0.3
var full := TALL
## Where the top leans to, over the ground.
var lean := Vector2.ZERO
## True from when it starts to sink, to burn or to fall.
var going := false

var _skins: Array[ShaderMaterial] = []
var _crown := AnimatableBody3D.new()
var _crown_skin: ShaderMaterial
var _body := AnimatableBody3D.new()
var _growing: Tween
var _rides := false
var _joints := 0
var _swing := Vector2.ZERO
var _swinging := Vector2.ZERO
var _wither := 0.0
var _burn_from := 0.0
var _burn := -1.0
var _since_flame := 0.0
var _since_drink := 0.0
var _since_leaf := 0.0
## It burns at its foot. Then which way it goes over and from where, for how long it has, how
## far over it is, how much it still bends, and whether it lies.
var _at_foot := false
var _falls_to := Vector3.ZERO
var _foot := Vector3.ZERO
var _bend := 1.0
var _falling := 0.0
var _tilt := 0.0
var _lies := false
var _stump: MeshInstance3D


# --- Where it can grow --------------------------------------------------------------

## What it would do at this spot: {at, full, lean}, or empty if there is no room.
static func plan(at: Vector3, tall := TALL) -> Dictionary:
	var matter := Matter.current
	var chest := at + Vector3.UP * 1.2
	var wall := {}
	for n in 12:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * n / 12)
		var hit := matter.ray(chest, chest + way * 2.4, Matter.GROUND)
		if hit and absf(hit.normal.y) < 0.35 and (wall.is_empty() or hit.position.distance_to(chest) < wall.position.distance_to(chest)):
			wall = hit
	var found := {at = at, full = tall, lean = Vector2.ZERO}
	if wall:
		found = _up_the_wall(at, wall, tall)
	var over := matter.ray(found.at + Vector3.UP * 0.5, found.at + Vector3.UP * (found.full + HEADROOM), Matter.GROUND)
	if over:
		found.full = over.position.y - found.at.y - HEADROOM
	return found if found.full >= SHORTEST else {}


## As tall as the wall, leaning so that the leaves meet its top edge.
static func _up_the_wall(at: Vector3, wall: Dictionary, tall: float) -> Dictionary:
	var matter := Matter.current
	var out := Vector3(wall.normal.x, 0, wall.normal.z).normalized()
	var face := Vector3(wall.position.x, at.y, wall.position.z)
	var foot := face + out * maxf((at - face).dot(out), 0.8)
	var floor_hit := matter.ray(foot + Vector3.UP * 1.2, foot + Vector3.DOWN * 2.0, Matter.GROUND)
	if floor_hit:
		foot.y = floor_hit.position.y
	var high := 1.5
	while high < TALLEST and matter.ray(foot + Vector3.UP * high, face - out * 0.7 + Vector3.UP * high, Matter.GROUND):
		high += 0.4
	if high >= TALLEST:
		return {at = foot, full = tall, lean = Vector2.ZERO}
	var inside := face - out * 0.4 + Vector3.UP * (high + 1.0)
	var top := matter.ray(inside, inside + Vector3.DOWN * 2.6, Matter.GROUND)
	if top.is_empty() or top.normal.y < 0.5:
		return {at = foot, full = maxf(high, SHORTEST), lean = Vector2.ZERO}
	# Clear of any eaves on the way up.
	var clear := 0.6
	for eaves: float in [0.3, 0.5, 0.7]:
		var below := face + out * eaves + Vector3.UP * 1.5
		if matter.ray(below, below + Vector3.UP * (high + 0.5), Matter.GROUND):
			clear = eaves + 0.5
	var goal := face + out * clear
	return {at = foot, full = clampf(top.position.y - foot.y + 0.14, SHORTEST, TALLEST), lean = Vector2(goal.x - foot.x, goal.z - foot.z)}


## The one within reach of somebody here who is pushing this way.
static func in_reach(feet: Vector3, push: Vector3) -> Beanstalk:
	for stalk in all:
		var high := feet.y - stalk.global_position.y + HIPS
		if stalk.going or high < 0.2 or high > stalk.up - REACHES + HIPS:
			continue
		var off := stalk.global_position + stalk.middle(high) - feet
		off.y = 0.0
		if off.length() < HOLD and off.normalized().dot(push) > 0.45:
			return stalk
	return null


## The one whose top this person is standing on.
static func under(feet: Vector3) -> Beanstalk:
	for stalk in all:
		var off := feet - stalk._crown.global_position
		if not stalk.going and stalk.up > REACHES + 0.4 and absf(off.y) < 0.35 and Vector2(off.x, off.z).length() < CROWN + 0.25:
			return stalk
	return null


## The one this spot is on, up its side or on its leaves.
static func at_spot(at: Vector3) -> Beanstalk:
	for stalk in all:
		var high := clampf(at.y - stalk.global_position.y, 0.0, stalk.up)
		if not stalk.going and at.distance_to(stalk.global_position + stalk.middle(high)) < CROWN + 0.6:
			return stalk
	return null


## The middle of the stalk at a height, as it is drawn. vine.gdshaderinc has to say
## the same.
func middle(high: float) -> Vector3:
	var share := high / full
	var aside := Vector2(sin(high * 0.8), 1.0 - cos(high * 0.6)) * 0.13 * smoothstep(0.0, 2.0, high) + (lean + _swing) * share * share
	return Vector3(aside.x * _bend, high, aside.y * _bend)


# --- Growing ------------------------------------------------------------------------

func _ready() -> void:
	all.append(self)
	if all.size() > MOST:
		all[0]._sink()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build()
	var goal := full
	_rides = Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length() < CROWN * 0.8 and absf(player.global_position.y - global_position.y) < 0.6
	_grow_to(goal, GROWS_IN)
	for body: AnimatableBody3D in [_crown, _body]:
		body.add_collision_exception_with(player)
	_growing.tween_callback(func() -> void:
		_rides = false
		for body: AnimatableBody3D in [_crown, _body]:
			body.remove_collision_exception_with(player))
	Matter.current.heated.connect(_on_heated)
	Matter.current.doused.connect(_on_doused)
	Matter.current.blown.connect(_on_blown)
	spell.join(self)
	spell.ended.connect(_sink)
	_show_growth()


func _exit_tree() -> void:
	all.erase(self)


func _grow_to(goal: float, seconds: float) -> void:
	if _growing and _growing.is_valid():
		_growing.kill()
	_growing = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_growing.tween_property(self, "up", goal, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Water makes it taller, and gives it some of its time back.
func drink(litres: float) -> void:
	var goal := minf(full + litres * 0.5, TALLEST)
	var over := Matter.current.ray(global_position + middle(up) + Vector3.UP * 0.3, global_position + middle(up) + Vector3.UP * (goal - up + HEADROOM), Matter.GROUND)
	if over:
		goal = minf(goal, over.position.y - global_position.y - HEADROOM)
	spell.renew(litres * 8.0)
	if going or goal < full + 0.2:
		return
	# It grows on straight from where it leans now.
	lean *= pow(goal / full, 2.0)
	full = goal
	_grow_to(goal, 1.0)
	_shake_leaves(6)


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	# The top swings back like a spring.
	_swinging += (-_swing * 26.0 - _swinging * 2.4) * delta
	_swing += _swinging * delta
	if not going or _lies:
		_wither = clampf(1.0 - spell.left() / WITHERS_FOR, 0.0, 1.0) if is_instance_valid(spell) else 1.0
	if _falls_to != Vector3.ZERO:
		if not _lies:
			_fall_on(delta)
		_burn_on(delta)
		_show_growth()
		return
	_add_joints()
	var top := global_position + middle(up)
	var moved := top - _crown.global_position
	_crown.global_position = top
	_carry(top, moved)
	if _growing.is_running():
		_since_leaf += delta
		if _since_leaf > 0.12:
			_since_leaf = 0.0
			get_parent().add_child(Growth.petals(top - Vector3.UP * 0.4, 3, 0.4, Growth.BEAN_LEAF, 0.8))
			player.arm().shake(0.018)
	_since_drink += delta
	if _since_drink > 0.4 and not going:
		_since_drink = 0.0
		var litres := Matter.current.water.drink(global_position, 1.3, 1.5)
		if litres > 0.05:
			drink(litres)
	_burn_on(delta)
	_show_growth()


func _show_growth() -> void:
	for skin in _skins:
		skin.set_shader_parameter("up", up)
		skin.set_shader_parameter("full", full)
		skin.set_shader_parameter("lean", lean + _swing)
		skin.set_shader_parameter("bend", _bend)
		skin.set_shader_parameter("wither", _wither)
		skin.set_shader_parameter("burn_from", _burn_from)
		skin.set_shader_parameter("burn", _burn)
	_crown_skin.set_shader_parameter("open", clampf(up / 2.2, 0.35, 1.0) * clampf(up / 0.5, 0.0, 1.0))


## Takes whoever stands on top along with it. The physics alone would let them slip.
func _carry(top: Vector3, moved: Vector3) -> void:
	var off := player.global_position - top
	if player.stalk or moved == Vector3.ZERO or not _growing.is_running() and not going:
		return
	if Vector2(off.x, off.z).length() < CROWN + 0.1 and absf(off.y + moved.y) < 0.45 or _rides:
		player.global_position += Vector3(moved.x, 0, moved.z)
		if moved.y > 0.0 or off.y < 0.1:
			player.global_position.y = top.y + 0.01
			player.velocity.y = 0.0


## The stalk is solid as far up as it has grown.
func _add_joints() -> void:
	while _joints + 1.0 < up:
		var shape := CollisionShape3D.new()
		var post := CylinderShape3D.new()
		post.radius = STEM_WIDE
		post.height = 1.05
		shape.shape = post
		var low := middle(_joints)
		var high := middle(_joints + 1.0)
		shape.transform = Transform3D(Shapes.upright_on((high - low).normalized()), (low + high) / 2.0)
		_body.add_child(shape)
		_joints += 1


# --- What happens to it ----------------------------------------------------------------

func _on_heated(at: Vector3) -> void:
	var here := at - global_position
	var high := clampf(here.y, 0.0, up)
	if _lies:
		_catch_where_it_lies(at)
		return
	if _burn >= 0.0 or going or not is_inside_tree() or here.distance_to(middle(high)) > (1.3 if high > up - 0.5 else 0.8):
		return
	_burn_from = high
	_burn = 0.0


func _burn_on(delta: float) -> void:
	if _burn < 0.0 or _at_foot:
		return
	_burn += delta * BURNS
	_since_flame += delta
	if _since_flame > 0.09:
		_since_flame = 0.0
		for way: float in [-1.0, 1.0]:
			var high := _burn_from + way * _burn * randf_range(0.75, 1.0)
			if high > 0.0 and high < up:
				_flame_at(high)
	if player.stalk == self and absf(player.grip_height() + HIPS - _burn_from) < _burn:
		player.let_go()
	if _burn > maxf(_burn_from, up - _burn_from) + 0.6 and _lies:
		_rot()
	elif _burn > maxf(_burn_from, up - _burn_from) + 0.6 and not going:
		going = true
		_drop()
		# It falls in on itself, black.
		Matter.current.heat_spot.call_deferred({position = global_position, normal = Vector3.UP, collider = Matter.current.ground_body()})
		_come_down(1.1)


func _flame_at(high: float) -> void:
	var flame := Flame.new()
	flame.shines = randf() < 0.25
	flame.tall = randf_range(0.5, 0.95)
	flame.position = to_global(middle(high)) + Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25))
	get_parent().add_child(flame)
	flame.flare(0.18)
	get_parent().add_child(Shapes.sparks(flame.position, Color("ffb14e"), 5, 1.6, 1.0, 0.035, -1.0))
	get_tree().create_timer(randf_range(0.7, 1.3), false).timeout.connect(flame.die_down.bind(0.3))


func _on_doused(at: Vector3, reach: float) -> void:
	var here := at - global_position
	if going or not is_inside_tree() or here.distance_to(middle(clampf(here.y, 0.0, up))) > reach + 0.4:
		return
	if _burn >= 0.0:
		_burn = -1.0
		Matter.current.puff(at, Color("e8eef2"), 0.4)
	else:
		drink(2.0)


func _on_blown(centre: Vector3, reach: float, wind: Vector3) -> void:
	if is_inside_tree() and centre.distance_to(global_position + middle(clampf(centre.y - global_position.y, 0.0, up))) < reach + 0.5:
		_swinging += Vector2(wind.x, wind.z) * 0.012 * minf(up / 5.0, 1.5)
		if randf() < 0.08:
			_shake_leaves(3)


func _shake_leaves(count: int) -> void:
	get_parent().add_child(Growth.petals(global_position + middle(up * randf_range(0.4, 0.9)), count, 0.6, Growth.BEAN_LEAF, 0.5))


## Its time is up. It lets everybody down gently.
func _sink() -> void:
	if _lies:
		_rot()
	if going:
		return
	going = true
	_wither = 1.0
	_come_down(clampf(up / 2.6, 1.6, 4.5))


## Whoever is on it falls.
func _drop() -> void:
	_crown.collision_layer = 0
	_body.collision_layer = 0
	if player.stalk == self:
		player.let_go()


func _come_down(seconds: float) -> void:
	if _growing.is_valid():
		_growing.kill()
	_body.collision_layer = 0
	_growing = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_growing.tween_property(self, "up", 0.02, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_growing.tween_callback(func() -> void:
		_drop()
		get_parent().add_child(Shapes.dust_ring(global_position + Vector3.UP * 0.08, Color("a08a66"), 0.9, 12))
		get_parent().add_child(Growth.petals(global_position + Vector3.UP * 0.3, 10, 0.5, Growth.BEAN_LEAF, 1.2))
		visible = false)
	_growing.tween_interval(1.5)
	_growing.tween_callback(queue_free)


# --- It falls ----------------------------------------------------------------------------

## The one near this spot whose foot is burning through.
static func burning_through(at: Vector3) -> Beanstalk:
	for stalk in all:
		if stalk._at_foot and stalk._falls_to == Vector3.ZERO and Vector2(at.x - stalk.global_position.x, at.z - stalk.global_position.z).length() < CROWN + 0.6 + stalk.lean.length():
			return stalk
	return null


## Fire has got hold of its foot. It doesn't run up the stalk, it eats through it there.
func burn_through(over: float) -> void:
	going = true
	_at_foot = true
	_burn_from = BURNS_AT
	_burn = 0.0
	if _growing.is_valid():
		_growing.kill()
	create_tween().tween_property(self, "_burn", 0.62, over)


## It goes over this way, or beside a wall as near to this way as there is room, and lies
## there for as long as the clock says.
func topple(way: Vector3, clock: LastingSpell) -> void:
	if is_instance_valid(spell):
		spell.part(self)
	spell = clock
	spell.join(self)
	spell.ended.connect(_rot)
	_drop()
	_leave_a_stump()
	_foot = global_position
	_falls_to = _with_room(Vector3(way.x, 0.0, way.z).normalized())


func _leave_a_stump() -> void:
	_stump = MeshInstance3D.new()
	_stump.mesh = _stems
	var skin: ShaderMaterial = _skins[0].duplicate()
	skin.set_shader_parameter("part_to", BURNS_AT + 0.06)
	_stump.material_override = skin
	_stump.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 3, 4))
	_stump.top_level = true
	add_child(_stump)
	_stump.global_transform = global_transform
	for other in _skins:
		other.set_shader_parameter("part_from", BURNS_AT)
		other.set_shader_parameter("roots", 0.0)


func _with_room(way: Vector3) -> Vector3:
	var best := way
	var most := 0.0
	for turn in ASIDE:
		var turned := way.rotated(Vector3.UP, deg_to_rad(turn))
		var over := _gets_to(turned, 0.0, FAR_OVER, 0.12, 1.7)
		if over > most:
			most = over
			best = turned
		if over >= FAR_OVER:
			break
	return best


## How far over it gets on its way from one angle to another before some part of it comes
## onto something: ground, a wall, a ledge, or the water, which it floats on.
func _gets_to(way: Vector3, from: float, to: float, step: float, apart: float) -> float:
	var steps := maxi(ceili((to - from) / step), 1)
	var before := _lower_side(way, from, apart)
	for n in steps:
		var next := _lower_side(way, lerpf(from, to, (n + 1.0) / steps), apart)
		for k in next.size():
			if next[k].y < Matter.current.water_top(next[k]) or Matter.current.ray(before[k], next[k], Matter.GROUND | Matter.BIG, [player.get_rid()]):
				return lerpf(from, to, float(n) / steps)
		before = next
	return to


## How it is once it is so far over. It is as thick as it is, so its lower end comes up a
## little for it to lie level.
func _over(way: Vector3, tilt: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP.cross(way), tilt), _foot + Vector3.UP * LIES_AT * sin(tilt))


## Where its lower side is then, at places this far apart along it.
func _lower_side(way: Vector3, tilt: float, apart: float) -> PackedVector3Array:
	var over := _over(way, tilt)
	var places := PackedVector3Array()
	var high := 1.2
	while high < up:
		places.append(over * (middle(high) + way * LIES_AT))
		high += apart
	places.append(over * (middle(up) + way * LIES_AT))
	return places


func _fall_on(delta: float) -> void:
	_falling += delta
	var to := TOPPLES.x * _falling * _falling + TOPPLES.y * pow(_falling, 3.0)
	# It has nothing to lean on any more, and is straight by the time that it lies.
	_bend = 1.0 - smoothstep(0.0, 1.3, _tilt)
	_tilt = _gets_to(_falls_to, _tilt, to, 0.035, 0.8)
	global_transform = _over(_falls_to, _tilt)
	# The leaves at the top hang on, and lie nearly level.
	_crown.position = middle(up)
	_crown.basis = basis.inverse() * _over(_falls_to, _tilt * 0.12).basis
	if _tilt < to or _tilt > PI * 0.75:
		_land()


## It comes down with dust all along it, and from now on somebody can walk on it.
func _land() -> void:
	_lies = true
	_at_foot = false
	_burn = -1.0
	var world := get_parent()
	var tip := to_global(middle(up))
	var high := BURNS_AT + 0.6
	while high < up:
		var at := to_global(middle(high))
		var ground := Matter.current.ray(at + Vector3.UP * 0.3, at + Vector3.DOWN * 1.2, Matter.GROUND)
		if ground:
			world.add_child(Flecks.burst("dust", ground.position, 0.75, Vector3.UP, _falls_to))
		high += 1.0
	var is_afloat := tip.y - 0.4 < Matter.current.water_top(tip)
	world.add_child(Flecks.burst("hit water" if is_afloat else "hit earth", tip, 1.0))
	world.add_child(Flecks.burst("leaves", tip, 1.25, Vector3.UP, _falls_to))
	world.add_child(Growth.petals(tip, 16, 1.2, Growth.BEAN_LEAF, 1.6))
	player.arm().shake(clampf(0.03 * up * (1.0 - player.global_position.distance_to(tip) / 40.0), 0.03, 0.2))
	_push_aside(tip)
	_lay_the_bridge()


## What is loose where it comes down rolls off to one side of it.
func _push_aside(tip: Vector3) -> void:
	var across := _falls_to.cross(Vector3.UP)
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or thing.freeze:
			continue
		var off := thing.middle() - Geometry3D.get_closest_point_to_segment(thing.middle(), global_position, tip)
		if off.length() < 0.7:
			thing.sleeping = false
			thing.apply_central_impulse((across * (1.0 if off.dot(across) >= 0.0 else -1.0) + Vector3.UP * 0.7) * thing.mass * 2.5)


## A way along the top of it, as wide as a person needs.
func _lay_the_bridge() -> void:
	for shape in _body.get_children():
		shape.queue_free()
	var back := _body.global_transform.affine_inverse()
	var low := BURNS_AT
	while low < up:
		var from := to_global(middle(low))
		var to := to_global(middle(minf(low + 1.0, up)))
		var along := (to - from).normalized()
		var aside := along.cross(Vector3.UP)
		# Nobody walks up what leans on a wall.
		if from.distance_to(to) > 0.05 and aside.length() > 0.5:
			aside = aside.normalized()
			var plank := BoxShape3D.new()
			plank.size = Vector3(BRIDGE, 0.12, from.distance_to(to) + 0.1)
			var shape := CollisionShape3D.new()
			shape.shape = plank
			shape.transform = back * Transform3D(Basis(aside, aside.cross(along), -along), (from + to) / 2.0 + Vector3.UP * (LIES_AT - 0.05))
			_body.add_child(shape)
		low += 1.0
	# The detective only walks out over deep water on what counts as ground. But it won't
	# be there for good.
	_body.collision_layer = Matter.GROUND | Matter.BIG
	_body.set_meta("passing", true)
	# Whoever it has come down on stands on it.
	var near := Geometry3D.get_closest_point_to_segment(player.global_position, to_global(middle(BURNS_AT)), to_global(middle(up)))
	var off := player.global_position - near
	if Vector2(off.x, off.z).length() < BRIDGE and absf(off.y) < 0.5:
		player.global_position.y = near.y + LIES_AT + 0.05
		player.velocity.y = 0.0


## Fire on it where it lies runs along it both ways, and then it is gone. The stump burns
## on its own.
func _catch_where_it_lies(at: Vector3) -> void:
	var from := to_global(middle(BURNS_AT + 1.0))
	var tip := to_global(middle(up))
	var near := Geometry3D.get_closest_point_to_segment(at, from, tip)
	if _burn >= 0.0 or _body.collision_layer == 0 or near.distance_to(at) > 0.9 or near.is_equal_approx(from):
		return
	_burn_from = BURNS_AT + 1.0 + near.distance_to(from)
	_burn = 0.0


func _rot() -> void:
	if not _lies or _body.collision_layer == 0:
		return
	_body.collision_layer = 0
	var rots := create_tween()
	rots.tween_property(self, "position:y", position.y - 1.0, ROTS_IN).set_ease(Tween.EASE_IN)
	rots.parallel().tween_property(_stump, "global_position:y", global_position.y - 0.8, ROTS_IN)
	rots.tween_callback(queue_free)


# --- How it looks ------------------------------------------------------------------------

func _build() -> void:
	if _stems == null:
		_stems = _stem_mesh()
		_leaf = _leaf_mesh()
		_card = _card_mesh()
		_top = _crown_mesh()
	var stem := MeshInstance3D.new()
	stem.mesh = _stems
	stem.material_override = _paint("res://magic/vine.gdshader")
	add_child(stem)
	var leaves: Array[Color] = []
	var extras: Array[Color] = []
	var high := 0.55
	var turn := randf() * TAU
	while high < TALLEST:
		leaves.append(Color(high, fposmod(turn, TAU), lerpf(0.95, 0.68, high / TALLEST) * randf_range(0.85, 1.15), 0))
		if leaves.size() % 2 == 0:
			@warning_ignore("integer_division")
			var cell: int = [Growth.BEAN_FLOWER, Growth.TENDRIL, Growth.BEAN_FLOWER, Growth.PODS][(leaves.size() / 2) % 4]
			extras.append(Color(high + 0.15, fposmod(turn + 1.7, TAU), 0.62 if cell == Growth.PODS else 0.52, cell))
		turn += 2.4
		high += randf_range(0.26, 0.38)
	for part: Array in [[_leaf, leaves], [_card, extras]]:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = part[0]
		many.instance_count = part[1].size()
		for n in many.instance_count:
			many.set_instance_transform(n, Transform3D.IDENTITY)
			many.set_instance_custom_data(n, part[1][n])
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = many
		shown.material_override = _paint("res://magic/vine_leaf.gdshader")
		add_child(shown)
	# The shaders move everything, so Godot has to be told where it might be.
	for shown: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		shown.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, TALLEST + 3.0, 8))
	for body: AnimatableBody3D in [_body, _crown]:
		body.collision_layer = Matter.BIG
		body.collision_mask = 0
		body.sync_to_physics = false
		body.set_meta("tags", Reactions.tags("beanstalk"))
		body.set_meta("burns_by_itself", true)
		add_child(body)
	var disc := CylinderShape3D.new()
	disc.radius = CROWN
	disc.height = 0.12
	var shape := CollisionShape3D.new()
	shape.shape = disc
	shape.position.y = -0.06
	_crown.add_child(shape)
	_crown_skin = _paint("res://magic/vine_leaf.gdshader")
	_crown_skin.set_shader_parameter("crown", 1.0)
	var top := MeshInstance3D.new()
	top.mesh = _top
	top.material_override = _crown_skin
	_crown.add_child(top)
	_crown.position = middle(up)


func _paint(shader: String) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = load(shader)
	skin.set_shader_parameter("plants", load("res://magic/plants.png"))
	_skins.append(skin)
	return skin


## Tubes that say only which stem they are, how far along and how far round.
static func _stem_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for kind: Array in [[3, 46, 6, 0], [6, 8, 5, 1]]:
		var rings: int = kind[1]
		var sides: int = kind[2]
		for strand: int in kind[0]:
			for ring in rings:
				for side in sides:
					for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
						var round_it := float(side + corner.x) / sides
						tool.set_uv(Vector2(round_it, float(ring + corner.y) / rings))
						tool.set_uv2(Vector2(strand, kind[3]))
						tool.add_vertex(Vector3(cos(round_it * TAU), 0, sin(round_it * TAU)))
	return tool.commit()


## Three heart-shaped leaves on one stalk, as beans have.
static func _leaf_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_blade(tool, Transform3D.IDENTITY, 0.05, 0.5, 0.0, Growth.STEM)
	for leaf: Array in [[0.0, 0.46, 0.78], [1.15, 0.4, 0.66], [-1.15, 0.4, 0.66]]:
		_blade(tool, Transform3D(Basis(Vector3.BACK, leaf[0]), Vector3(0, leaf[1], 0)), leaf[2], leaf[2] * 1.1, 0.38, Growth.BEAN_LEAF)
	return tool.commit()


## Two crossed squares, for flowers, pods and tendrils.
static func _card_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_blade(tool, Transform3D.IDENTITY, 1.0, 1.0, 0.0, -1)
	_blade(tool, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO), 1.0, 1.0, 0.0, -1)
	return tool.commit()


## Two rings of big leaves, level enough to stand on, with flowers round the rim.
static func _crown_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 7:
		_lay(tool, TAU * n / 7.0, -0.05, 0.05, 1.45, 1.2, 0.2)
	for n in 6:
		_lay(tool, TAU * (n + 0.5) / 6.0, 0.0, 0.0, 1.05, 0.95, 0.04)
	for n in 5:
		var turn := TAU * n / 5.0 + 0.3
		var at := Vector3(cos(turn), -0.12, sin(turn)) * Vector3(1.08, 1, 1.08)
		var cell := Growth.TENDRIL if n % 2 else Growth.BEAN_FLOWER
		for cross: float in [0.0, PI / 2.0]:
			# Upright: along the card is up.
			_blade(tool, Transform3D(Basis(Vector3.UP, turn + cross), at), 0.5, 0.5, 0.0, cell)
	return tool.commit()


## One leaf laid out flat from the middle, face up.
static func _lay(tool: SurfaceTool, turn: float, high: float, start: float, long: float, wide: float, drop: float) -> void:
	var out := Vector3(cos(turn), 0, sin(turn))
	_blade(tool, Transform3D(Basis(Vector3.UP.cross(out) * -1.0, out, Vector3.UP), out * start + Vector3.UP * high), wide, long, drop, Growth.BEAN_LEAF)


## A leaf folded a little along its middle. X goes across it, Y along it and Z out
## of its face. `drop` is how far the tip hangs, as a share of its length.
static func _blade(tool: SurfaceTool, place: Transform3D, wide: float, long: float, drop: float, cell: int) -> void:
	for row in 2:
		for side in 2:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var across := (side + corner.x) / 2.0 - 0.5
				var far := (row + corner.y) / 2.0
				tool.set_uv(Vector2(across + 0.5, 1.0 - far))
				tool.set_uv2(Vector2(cell, 0))
				tool.set_normal(place.basis * Vector3(-across * 0.6, 0, 1).normalized())
				tool.add_vertex(place * Vector3(across * wide, far * long, (absf(across) * 0.22 * wide if drop > 0.0 else 0.0) - far * far * drop * long))
