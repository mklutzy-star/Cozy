class_name SpellLaser
extends Node3D
## What Laser does: one long line of a spell, from its ball to the first thing in the way.
## What is solid grows into a bar that can be walked on. SpellBeam is what it looks like.

const LONG := 20.0
## Metres a second that a bar grows, and that anything else runs out.
const GROWS := 12.0
const RUNS := 60.0
## A bar, across and down.
const WIDE := 0.9
const THICK := 0.25
## Its top is this far above the ground where it starts: a step that needs no climbing.
const STEP := 0.07
## Seconds of it that go into a wall of another spell before the two mix.
const MIXES := 0.7
## Radians a second that it swings with Homing, and how many things it looks at to find one
## that nothing hides.
const SWINGS := 1.6
const LOOKS_AT := 6
const STOPS := Matter.GROUND | Matter.SMALL | Matter.BIG | Matter.BARRIER | Matter.SHELL
## It can go through this many doors in space, and light comes back off this many shiny
## things. Each of those lets it go on for so many metres more.
const DOORS := 4
const BOUNCES := 4
const FURTHER := 8.0


## One straight piece of it. Each door that it goes through starts another, and so does each
## thing that it bounces off.
class Leg:
	var from: Vector3
	var way: Vector3
	var far: float
	var look: SpellBeam


## Every beam there is, so that what flies can tell when it goes through one.
static var all: Array[SpellLaser] = []

var ball: SpellBall
## What it ends on: {position, normal, collider}, or empty in the air.
var hit := {}
var length := 0.0

var _which := 0
var _legs: Array[Leg] = []
var _is_bar := false
var _wide := 0.0
var _body: AnimatableBody3D
var _box := BoxShape3D.new()
var _part: CollisionShape3D
var _is_gone := false
## How far it could get now.
var _far := 0.0
var _since_touch := 0.0
var _since_blown := 1.0
## With Homing: what it is after, and which way that has brought it.
var _wants: Scent
var _swung := Vector3.ZERO
var _since_sniff := INF
## How long it has been on one ball of another spell's wall, and which.
var _soaked := 0.0
var _into: SpellBall


func _init(of: SpellBall = null, which := 0) -> void:
	ball = of
	_which = which
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	var many := ball.group.spots.size()
	_is_bar = ball.ball.is_solid()
	if _is_bar:
		# Small makes it a rod, and Enlarge a road.
		var size := ball.radius / ball.ball.radius(0)
		_wide = maxf(WIDE * (size if size < 1.0 else 1.0 + (size - 1.0) * 0.45), 0.12)
		_wide = maxf(_wide, minf(many * ball.radius * 1.9, 6.0) if many > 1 else 0.0)
		_body = AnimatableBody3D.new()
		_body.collision_layer = Matter.GROUND
		_body.collision_mask = 0
		_body.sync_to_physics = false
		_body.set_meta("passing", true)
		_part = CollisionShape3D.new()
		_part.shape = _box
		_body.add_child(_part)
		add_child(_body)
	else:
		_wide = minf(ball.radius * 1.3 * sqrt(many), 3.0)
	_add_leg()
	_reach_out(0.0)
	if not _is_bar:
		for id in Aura.AT_ENDS:
			if ball.ball.can(id):
				ball.cast.world.add_child(Aura.of(id).at_end_of(self))
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if not Matter.current.paused and not _is_gone and ball.is_inside_tree():
		if ball.group.orders.homing:
			_hunt(delta)
		_reach_out(delta)
		if ball.ball.can("blow") and not _is_bar:
			_blow(delta)
		_since_touch += delta
		if _since_touch > Touch.EVERY:
			if ball.ball.can("hide") and not ball.ball.has("fire"):
				_bring_night()
			_go_into(_spell_on_the_way(), _since_touch)
			if hit and length > _far - 0.1:
				_touch(_since_touch)
			_since_touch = 0.0


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func start() -> Vector3:
	return _legs[0].from


## Where it ends now, and the place this far before that on its last leg.
func end() -> Vector3:
	return before(0.0)


func before(far: float) -> Vector3:
	var left := length
	for leg in _legs:
		if left <= leg.far or leg == _legs[-1]:
			return leg.from + leg.way * maxf(minf(left, leg.far) - far, 0.0)
		left -= leg.far
	return global_position


## Which way it points now.
func way() -> Vector3:
	return _swung if _swung else _rests()


func _add_leg() -> Leg:
	var leg := Leg.new()
	leg.look = SpellLook.beam(ball.ball, _wide)
	leg.look.top_level = true
	leg.look.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(leg.look)
	_legs.append(leg)
	return leg


## Homing swings it to the nearest thing that its elements want and that it can reach.
func _hunt(delta: float) -> void:
	_since_sniff += delta
	if _since_sniff > SpellNose.SNIFFS:
		_since_sniff = 0.0
		var hidden: Array[Scent] = []
		for n in LOOKS_AT:
			_wants = Scent.nearest(ball.ball, ball.global_position, LONG, hidden, ball.cast.player)
			if _wants == null or _is_in_sight(_wants):
				break
			hidden.append(_wants)
			_wants = null
	var now := _swung if _swung else _rests()
	var to := ball.global_position.direction_to(_wants.at()) if _wants and _wants.is_fresh() else _rests()
	var off := now.angle_to(to)
	var axis := now.cross(to)
	_swung = now.rotated(axis.normalized() if axis.length() > 0.001 else Vector3.UP, minf(off, SWINGS * delta)) if off > 0.001 else to


func _is_in_sight(scent: Scent) -> bool:
	var past: Array[RID] = []
	if is_instance_valid(ball.wall):
		past.append(ball.wall.get_rid())
	var there := scent.at()
	return Matter.current.ray(ball.global_position, there + there.direction_to(ball.global_position) * 0.15, Matter.GROUND | Matter.BARRIER, past).is_empty()


## Which way it points when nothing swings it.
func _rests() -> Vector3:
	var ahead := ball.group.beams[_which]
	if ball.group.how == "hand":
		var aim := Aim.from(ball.cast.player)
		var angle := PagePlan.angle(ball.group.orders.lasers.keys()[_which])
		# At an earlier spell if the crosshair is on one, so that the two can meet.
		var into := aim.ball(LONG)
		return Basis(Vector3.UP, -angle) * ball.global_position.direction_to(into.global_position if into else aim.point)
	return ahead.rotated(Vector3.UP, -TAU * ball.turned())


func _reach_out(delta: float) -> void:
	var from := ball.global_position
	var ahead := way()
	if _is_bar and ball.group.how == "stand":
		# Level with the ground, so that it can be walked onto.
		from.y += STEP + (ball.radius * 0.75 if not ball.group.rises else -ball.group.cell.y * 0.5)
	global_transform = _along(from, ahead)
	_far = _find_way(from, ahead)
	length = minf(length + (GROWS if _is_bar else RUNS) * delta, _far)
	var left := length
	for leg in _legs:
		leg.look.visible = left > 0.0
		leg.look.global_transform = _along(leg.from, leg.way)
		leg.look.length = minf(left, leg.far)
		left -= leg.far
	if _is_bar and length > 0.05:
		_box.size = Vector3(_wide, THICK, length)
		_part.position = Vector3(0, -THICK / 2.0, -length / 2.0)


static func _along(from: Vector3, ahead: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(ahead, Vector3.UP if absf(ahead.y) < 0.98 else Vector3.RIGHT), from)


## How far it gets in all, also through doors in space and off what is shiny. A bar grows as
## far as the first one.
func _find_way(from: Vector3, ahead: Vector3) -> float:
	var sum := 0.0
	var n := 0
	var most := LONG
	var bounces := BOUNCES if ball.ball.can("shine") and not _is_bar else 0
	while true:
		var leg := _legs[n] if n < _legs.size() else _add_leg()
		n += 1
		leg.from = from
		leg.way = ahead
		leg.far = _free(from, ahead)
		if leg.far > most - sum:
			leg.far = most - sum
			hit = {}
		var door := SpellDoor.on_the_way(from, from + ahead * leg.far)
		if door:
			leg.far = maxf((door.global_position - from).dot(ahead), 0.05)
			hit = {}
		sum += leg.far
		if door == null and hit and bounces > 0 and Matter.current.is_shiny(hit):
			bounces -= 1
			most += FURTHER
			from = hit.position + hit.normal * 0.02
			ahead = ahead.bounce(hit.normal)
			continue
		if door == null or _is_bar or n > DOORS + BOUNCES or sum > most - 0.1:
			break
		var out := door.through(from + ahead * leg.far, ahead)
		# It starts in the middle of the other one, where nobody sees it begin.
		from = door.to.global_position
		ahead = out.going
	for spare: Leg in _legs.slice(n):
		spare.look.queue_free()
	_legs.resize(n)
	return sum


## How far it gets in one go. Each further Laser the same way takes it through one more thing.
func _free(from: Vector3, ahead: Vector3) -> float:
	var past: Array[RID] = []
	if is_instance_valid(ball.wall):
		past.append(ball.wall.get_rid())
	if _body:
		past.append(_body.get_rid())
	# A bar feels its way just above itself, where somebody would walk.
	var lift := global_basis.y * 0.3 if _is_bar else Vector3.ZERO
	var eye := from + lift
	var through: int = ball.group.orders.lasers.values()[_which] - 1
	for n in through + 1:
		hit = Matter.current.ray(eye, from + lift + ahead * LONG, Matter.GROUND | Matter.BIG if _is_bar else STOPS, past)
		if hit.is_empty():
			break
		past.append(hit.collider.get_rid())
	var stop: Vector3 = hit.position if hit else from + lift + ahead * LONG
	var level := Matter.current.water_top(stop)
	if level > stop.y and from.y > level and not ball.ball.has("earth"):
		# The sea stops all but stone.
		stop = from + lift + ahead * ((level - from.y - lift.y) / ahead.y)
		hit = {position = stop, normal = Vector3.UP, collider = null, open_water = true}
	return (from + lift).distance_to(stop)


## Whatever it ends on feels it all the time.
func _touch(since: float) -> void:
	var touch := Touch.of(ball, hit)
	if ball.ball.has("fire"):
		Matter.current.warm(hit.position, 0.9, since * 1.5)
	if hit.collider is SpellWall and hit.collider.cast != ball.cast:
		# What is in the two of them mixes instead.
		return
	touch.gentle = true
	touch.way = _legs[-1].way * PageCast.THROWN
	touch.radius = _wide * 0.5
	touch.first = ball.cast.is_new_here(hit.position, 0.5)
	# All that is in the ball comes out every two seconds.
	touch.share = since / 2.0
	touch.go()


## The first ball of another spell that it shines on: a fire, a sheet of water or a shadow
## that it goes through, or the wall of rock or ice that stops it.
func _spell_on_the_way() -> SpellBall:
	var left := length
	for leg in _legs:
		var far := minf(left, leg.far)
		if far <= 0.0 or _is_bar:
			break
		var found := SpellBall.on_the_way(leg.from, leg.from + leg.way * far, _wide * 0.5, ball.cast, false, false)
		if found:
			return found
		left -= leg.far
	if hit and hit.collider is SpellWall and hit.collider.cast != ball.cast and length > _far - 0.1:
		return hit.collider.nearest(hit.position)
	return null


## Whether something this wide goes through it on its way from one place to another. A bar
## is solid, and is run into like anything else.
func crosses(from: Vector3, to: Vector3, wide: float) -> bool:
	if _is_bar or _is_gone:
		return false
	var left := length
	for leg in _legs:
		var far := minf(left, leg.far)
		if far <= 0.0:
			break
		var two := Geometry3D.get_closest_points_between_segments(from, to, leg.from, leg.from + leg.way * far)
		if two[0].distance_to(two[1]) < wide + _wide * 0.5:
			return true
		left -= leg.far
	return false


## Fire on a wall of ice melts a hole in it, and so on: what is in the two of them mixes,
## once it has been on the same one for a while. More of what it has already changes nothing.
func _go_into(other: SpellBall, since: float) -> void:
	if other and other.ball.holds(ball.ball):
		other = null
	_soaked = _soaked + since if other and _into == other else 0.0
	_into = other
	if other and _soaked > MIXES:
		_into = null
		other.mix(ball.ball, ball.power)


## What it is made of has changed, so it looks like that from here on.
func change() -> void:
	if _is_gone or _is_bar:
		return
	for leg in _legs:
		leg.look.leave(0.2)
		leg.look = SpellLook.beam(ball.ball, _wide)
		leg.look.top_level = true
		leg.look.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(leg.look)


## Every lamp and fire along it goes out.
func _bring_night() -> void:
	var left := length
	for leg in _legs:
		var far := clampf(left, 0.0, leg.far)
		left -= leg.far
		for n in ceili(far):
			Touch.of(ball, {position = leg.from + leg.way * minf(n + 0.5, far), normal = Vector3.UP}).put_out(0.6 + _wide * 0.5)


func _blow(delta: float) -> void:
	var speed := ball.ball.strength("blow", ball.size, ball.power) * 1.3
	_since_blown += delta
	var again := _since_blown > 0.7
	if again:
		_since_blown = 0.0
	var left := length
	for leg in _legs:
		var from := leg.from
		var to := from + leg.way * clampf(left, 0.0, leg.far)
		left -= leg.far
		Matter.current.blow_along(from, to, 0.35 + _wide * 0.5, speed)
		if not again:
			continue
		Matter.current.blown.emit(to, 0.8, leg.way * speed)
		for blaze: Blaze in Matter.current.blazes.duplicate():
			if blaze.is_burning() and Geometry3D.get_closest_point_to_segment(blaze.global_position, from, to).distance_to(blaze.global_position) < 0.8:
				if speed < Gust.HARD:
					blaze.fan()
				else:
					blaze.gust(Vector3(leg.way.x, 0, leg.way.z).normalized())


func leave() -> void:
	if _is_gone:
		return
	_is_gone = true
	reparent(ball.cast.world)
	if _body:
		_body.queue_free()
	for leg in _legs:
		leg.look.leave(0.35)
	get_tree().create_timer(0.6).timeout.connect(queue_free)
