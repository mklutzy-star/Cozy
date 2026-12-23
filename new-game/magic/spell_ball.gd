class_name SpellBall
extends Node3D
## One ball of a spell in the world. The page tells it what to do, one thing after
## another. It feels its way ahead with a ball a little smaller than itself, so that it
## can't go through anything.

enum Does {FORM, CIRCLE, ZAP, FLY, SEEK, GUARD, FLOAT, STAND, FOLLOW, SINK}

const STOPS := Matter.GROUND | Matter.SMALL | Matter.BIG | Matter.BARRIER | Matter.SHELL
const FEELS := 0.8
## Seconds it takes to form, to float to its place, and to zap.
const FORMS := 0.22
const DRIFTS := 0.5
const ZAPS := 0.12
## How far a zap swings out, and into how many pieces it breaks.
const JAG := 0.42
const JAGS := 8
## Metres after which it is gone, and seconds, for one that has nowhere to go.
const RANGE := 45.0
const LONGEST := 10.0
## The most of them that break in one moment.
const BREAKS := 2
## How often it can fly back from a barrier.
const BOUNCES := 4
## It is drawn in no closer than this when it circles in a tight place.
const TIGHT := 0.7
## How much bigger it gets by the end with Linger.
const LINGERS := 0.4
## Balls smaller than this go through a keyhole.
const KEYHOLE := 0.1
## An arrow of wind goes through this many things.
const PIERCES := 5
## How often one that stays where it is looks whether another spell has come to it, in
## seconds. What moves looks all the time. And how long the player is left to read what
## two spells made of each other before they are told of the next.
const LOOKS := 0.2
const TELLS := 2.5
## With Homing: how fast it floats, a little slower than the detective walks, and how fast
## it goes for something that came near while it waited.
const HOUND := 2.2
const POUNCES := 7.0
## A field gets in the way of what is flung at the detective this fast, and this far from
## them.
const GUARDS := 11.0
const GUARDS_AT := 0.75
## Fields that go round do the same: so many radians and metres a second.
const WHIRLS := 12.0
const LEAPS := 5.0
## Radians a second that it turns when thrown, and when it floats.
const TURNS := PI
const NIMBLE := 9.0
## A thrown one only breaks on what it runs into like this. It skims along the rest.
const HEAD_ON := 0.55
## Seconds that it pushes against something before it gives up.
const STUBBORN := 1.2
## Points along a zap where it leaves some of itself, and how much of it in each.
const TRAILS := 6
const TRAIL := 0.12
## How much of its speed is left to stone that falls into the sea.
const SINKS := 0.35
## Metres a second that a door of earth goes through a wall.
const BORES := 5.0
## Side by side they look this much bigger, so that a wall of them has no gaps. What flies
## between two of them is still in reach at this many times their radius.
const FILLS := 1.18
const REACHES := 1.35

static var all: Array[SpellBall] = []
## The tick in which the player was last told what two spells made of each other.
static var _told_at := -10000
static var _broke_at := 0
static var _broken := 0

var cast: PageCast
var group: PageCast.Group
var ball: Ball
var radius: float: set = _set_radius
## How big it is as Ball counts it, and how many times as strong.
var size := 0
var power := 1.0
var look: SpellLook
## Seconds before it begins to form.
var wait := 0.0
## Where it forms, and where it goes from there.
var start := Vector3.ZERO
var place := Vector3.ZERO
var velocity := Vector3.ZERO
## The wall it is part of.
var wall: SpellWall
## The force field round it, or round the wall that it is in.
var field: SpellField
## What it is stuck in.
var stuck_in: Node3D
## With Homing, what it is after.
var nose: SpellNose
## With dark in it, the thing whose shadow it has pinned.
var pinned: Thing

var _does := Does.FORM
## Which one of its group it is.
var _which := 0
## From the middle of its group, or of its circle.
var _off := Vector3.ZERO
var _age := 0.0
## Seconds that it has been doing what it does now.
var _since := 0.0
## How long ago it looked whether another spell has come to where it is.
var _since_look := randf() * LOOKS
## The beams of other spells that it has flown through.
var _crossed: Array[SpellLaser] = []
var _flown := 0.0
var _bounced := 0
## How far round, and how far out, it is on its circle.
var _round := 0.0
var _out := 0.0
var _jags: Array[Vector3] = []
var _blocked := 0.0
var _since_sniff := randf() * SpellNose.SNIFFS
var _stuck_at := Transform3D.IDENTITY
## The size it had when it settled down.
var _base := 0.0
var _moment := PageCast.MOMENT
var _is_gone := false
## What it lies on or sticks to: {position, normal, collider}, once that is known.
var _on := {}
var _since_touch := 0.0
var _since_catch := INF
var _touches := 0
var _since_blown := 1.0
var _pierced := 0
var _is_under := false
## A zap that goes into a door: which one, how much further it can go, and where to.
var _into: SpellDoor
var _left := 0.0
var _on_from := Vector3.ZERO
## Where a door of earth comes out of a wall: {position, normal, collider}.
var _far_side := {}
## Seconds since its last ring of Area, and where that left something on the ground.
var _since_ring := INF
var rang_at := Vector3.INF
## The light it gives, if it is the one of its group that has it.
var _light: Glow
## What it carries with it, and the ball that this is right for.
var _auras: Dictionary[String, Aura] = {}
var _aura_of: Ball
var _feeler := PhysicsShapeQueryParameters3D.new()


func _init(of: PageCast = null, its_group: PageCast.Group = null, which := 0) -> void:
	cast = of
	group = its_group
	_which = which
	ball = of.plan.ball
	power = of.plan.power(group.landed)
	size = of.plan.size_after() if group.landed else of.plan.first.size
	# In a wall they take turns, so that they don't all do their work in the same moment.
	_since_touch = Touch.EVERY * 0.6 - (which % 15) / 60.0
	look = SpellLook.new(ball, group.radius)
	radius = group.radius
	_base = radius
	look.arrow = group.is_arrow or group.zaps > 0.0
	look.strong = mini(of.plan.first.strong + (of.plan.later.strong if group.landed else 0), 3)
	if _is_piece():
		look.stand_as(group.cell / group.radius, group.turn.inverse() * (group.spots[which] - group.middle()) / group.radius, group.rows[which] == group.rows.max(), group.on_ground and group.rows[which] == 0, group.is_last(which, -1.0), group.is_last(which, 1.0))
	elif group.is_arrow:
		look.fly_as_arrow()
	_feeler.shape = SphereShape3D.new()
	_feeler.collision_mask = STOPS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON


func _enter_tree() -> void:
	all.append(self)


func _ready() -> void:
	add_child(look)
	look.scale = Vector3.ONE * 0.01
	if group.is_arrow:
		look.point(group.goal - start)
	if leads():
		# One light for all of them, or a wall of fire would take every lamp there is.
		_light = Glow.new()
		add_child(_light)
		_shine()
	if group.how == "circle":
		_off = group.turn.inverse() * (place - centre())
		_out = Vector2(_off.x, _off.z).length()
	else:
		_off = place - group.middle()
	if radius < KEYHOLE:
		# Shut doors and shutters don't stop it.
		_feeler.exclude = DoorsAndWindows.all.map(func(those: DoorsAndWindows) -> RID: return those.get_rid())
	if not wall:
		global_transform = Transform3D(group.turn, start)
		reset_physics_interpolation()
	_put_in_a_field()


func _exit_tree() -> void:
	all.erase(self)


## One that isn't in a wall has a field of its own.
func _put_in_a_field() -> void:
	if ball.can("field") and not is_instance_valid(field):
		field = SpellField.new([self] as Array[SpellBall])
		add_child(field)
	if is_instance_valid(field):
		_feeler.exclude = _feeler.exclude + [field.get_rid()]


func _physics_process(delta: float) -> void:
	if Matter.current.paused or _is_gone:
		return
	_age += delta
	_since += delta
	match _does:
		Does.FORM:
			_form()
		Does.CIRCLE:
			_circle(delta)
		Does.ZAP:
			_zap()
		Does.FLY:
			_fly(delta)
		Does.SEEK:
			_seek(delta)
		Does.GUARD:
			_guard(delta)
		Does.FLOAT:
			_float(delta)
		Does.SINK:
			_sink()
		Does.FOLLOW:
			if group.how == "round":
				global_position = cast.player.global_position + Vector3.UP * Bubble.MIDDLE
			else:
				global_position = cast.player.model.right_hand.global_position + cast.player.facing() * 0.2
	if _is_gone:
		return
	if stuck_in:
		if is_instance_valid(stuck_in) and stuck_in.is_inside_tree():
			global_transform = stuck_in.global_transform * _stuck_at
		else:
			end()
			return
	if group.orders.area > 0 and _does != Does.FORM and leads():
		_since_ring += delta
		if _since_ring >= SpellWave.AGAIN:
			_since_ring = 0.0
			cast.ring(self)
	if is_there():
		if _aura_of != ball:
			_carry()
		_live(delta)
		if not _is_gone and _does != Does.SEEK:
			_look_about(delta)


func is_there() -> bool:
	return (_does in [Does.CIRCLE, Does.GUARD, Does.FLOAT, Does.STAND, Does.FOLLOW] or _does == Does.SEEK and group.speed <= 0.0) and not _is_gone


## It is a piece of a wall or a block of rock, and has flat sides.
func is_block() -> bool:
	return look.form == SpellLook.Form.BLOCK


## Whether it begins as one. Where several stand together each is a piece of one wall or
## pillar. One by itself is a block if it is rock, and a fire, a bush or a spring if it
## stands on the ground. Only a rock as big as a boulder stays round.
func _is_piece() -> bool:
	if group.how != "stand" or group.cell == Vector3.ZERO:
		return false
	if group.spots.size() > 1:
		return true
	return ball.is_rock() and group.radius <= SpellWall.ROUND or group.on_ground and not ball.is_rock()


## Which one of its group it is, and which of all the balls that go the same way.
func nth() -> int:
	return _which


## True for the one of its group that does what they all do together.
func leads() -> bool:
	return _which == group.first()


## The middle of all that stand together, or of its circle.
func heart() -> Vector3:
	if group.how == "circle" and not is_moving():
		return centre()
	return group.middle() if _does == Does.STAND and group.spots.size() > 1 else global_position


func lane() -> int:
	return group.lane * group.spots.size() + _which


## Out of what it lies on or sticks to, or zero in the air.
func sits_on() -> Vector3:
	return _on.normal if _on else group.normal


## How many times it has gone round so far.
func turned() -> float:
	return _round


func is_moving() -> bool:
	return (_does in [Does.ZAP, Does.FLY] or _does == Does.SEEK and group.speed > 0.0) and not _is_gone


## It isn't in one place.
func goes() -> bool:
	return is_moving() or _does in [Does.CIRCLE, Does.GUARD, Does.SEEK]


## What goes on for as long as it is there.
func _live(delta: float) -> void:
	if group.orders.linger and (wall == null or group.balls.size() < 2) and is_instance_valid(cast.clock) and cast.clock.lasts < INF:
		radius = _base * (1.0 + LINGERS * (1.0 - cast.clock.left() / cast.clock.lasts))
	if group.how != "hand" and _does != Does.SEEK and not (wall and wall.is_moving()) and not _is_shut_in():
		_since_touch += delta
		if _since_touch > Touch.EVERY:
			_since_touch -= Touch.EVERY
			_brush()
	_since_catch += delta
	if _since_catch > Touch.EVERY and is_there() and group.how != "hand" and not _is_shut_in():
		_catch()
	if _light and ball.can("blow") and not ball.can("field"):
		_breathe(delta)
	if group.orders.homing:
		# With a beam, that does the hunting.
		if group.beams.is_empty() and (group.orders.stays or group.how == "circle"):
			_lie_in_wait(delta)
		return
	if group.landed or cast.plan.later.is_empty() or _which != 0:
		return
	_moment -= delta
	if _moment <= 0.0:
		_moment = INF
		cast.go_on_from(group)


## Light and dark in it work on the whole place round it. What has space in it keeps them in.
func _carry() -> void:
	_aura_of = ball
	for id in Aura.KINDS:
		var has := leads() and ball.can(id) and not ball.has("space") and (group.how != "hand" or id == "shine")
		if is_instance_valid(_auras.get(id)):
			if has:
				continue
			_auras[id].leave()
		_auras.erase(id)
		if has:
			_auras[id] = Aura.of(id).carried_by(self)
			cast.world.add_child(_auras[id])


## How far off its heat is felt, in metres. 0 without fire in it.
func warms() -> float:
	return radius * 1.4 + 0.4 if ball.has("fire") and _does != Does.FORM and group.how != "hand" else 0.0


## What is in a small field stays in it until that breaks. A big one is a room of its own.
func _is_shut_in() -> bool:
	return is_instance_valid(field) and stuck_in == null and (radius < SpellField.ROOM or ball.can("held_water") or ball.can("boiler"))


## A gentle touch of what is round it, and of what it lies on.
func _brush() -> void:
	_touches += 1
	var touch := Touch.of(self, _lies_on())
	touch.gentle = true
	touch.first = cast.is_new_here(touch.at, maxf(radius * 1.6, 0.6))
	if is_instance_valid(stuck_in) and stuck_in is Thing:
		touch.only = stuck_in
	# All that is in it drips out while it lives. In a wall they take turns.
	var lives := minf(cast.clock.lasts, 60.0) if is_instance_valid(cast.clock) else Ball.LIVES
	touch.share = Touch.EVERY / lives if _touches % maxi(group.balls.size(), 1) == _which % maxi(group.balls.size(), 1) else 0.0
	touch.go()


## What flies through it between two touches feels it too, and nothing else does.
func _catch() -> void:
	for thing in Matter.current.quick:
		if thing.middle().distance_to(global_position) < radius * REACHES + thing.half_size() * 0.7:
			_since_catch = 0.0
			var touch := Touch.of(self, {position = thing.middle(), normal = Vector3.UP}).at_thing(thing, thing.linear_velocity)
			touch.share = 0.0
			touch.go()
			return


## Its wall has taken it somewhere else.
func has_moved() -> void:
	_on = {}


## What is under it, or what it stuck to. In the air it is only where it is.
func _lies_on() -> Dictionary:
	if _on and (_on.has("open_water") or is_instance_valid(_on.collider)):
		return _on
	_on = {}
	var here := {position = global_position, normal = Vector3.UP, collider = null}
	if _does != Does.STAND:
		return here
	var past: Array[RID] = []
	if is_instance_valid(wall):
		past.append(wall.get_rid())
	var low := global_position + Vector3.DOWN * (radius * 1.3 + 0.12)
	var under := Matter.current.ray(global_position, low, Matter.GROUND | Matter.BIG, past)
	var level := Matter.current.water_top(global_position)
	if under and under.position.y > level:
		_on = under
	elif level > low.y:
		_on = {position = Vector3(global_position.x, level, global_position.z), normal = Vector3.UP, collider = null, open_water = true}
	return _on if _on else here


## Wind that stays blows all the time, outwards from the middle of them all.
func _breathe(delta: float) -> void:
	var middle := global_position
	var out := radius + 1.0
	if group.how == "circle":
		middle = centre()
		out += _out
	elif group.spots.size() > 1:
		out += group.spots[0].distance_to(group.spots[-1]) * 0.4
	var speed := ball.strength("blow", size, power)
	Matter.current.blow_out(middle, out, speed * 0.7)
	_since_blown += delta
	if _since_blown > 0.6:
		_since_blown = 0.0
		Matter.current.blown.emit(middle, out, Vector3.UP * speed)
	if group.orders.up > 1 and group.on_ground and not has_node("Updraft") and is_instance_valid(cast.clock):
		var draft := Updraft.new()
		draft.name = "Updraft"
		draft.tall = group.orders.up * group.cell.y * 3.0
		draft.wide = maxf(Updraft.WIDE, group.orders.across * group.cell.x * 0.5)
		draft.strong = power * power
		draft.player = cast.player
		draft.spell = cast.clock
		draft.top_level = true
		add_child(draft)
		draft.global_position = Vector3(group.middle().x, group.middle().y - group.orders.up * group.cell.y * 0.5, group.middle().z)


## A new size, which it grows or shrinks to.
func grow_to(wide: float) -> void:
	_base = wide
	# It springs up to a bigger size. Down to a smaller one, that would make it less than nothing.
	var springs := Tween.TRANS_BACK if wide > radius else Tween.TRANS_CUBIC
	create_tween().tween_property(self, "radius", wide, 0.45).set_trans(springs).set_ease(Tween.EASE_OUT)


# --- One thing after another -------------------------------------------------------------

func _do(what: Does) -> void:
	_does = what
	_since = 0.0


func _form() -> void:
	var formed := (_age - wait) / FORMS
	look.scale = Vector3.ONE * (clampf(sin(formed * 2.0) * 1.1, 0.01, 1.1) if formed < 1.0 else 1.0)
	if formed < 1.0:
		return
	match group.how:
		"stand":
			_do(Does.STAND)
		"float":
			_do(Does.FLOAT)
		"hand":
			_do(Does.FOLLOW)
		"round":
			_do(Does.FOLLOW)
			var air := Bubble.new()
			air.player = cast.player
			air.spell = cast.clock
			air.field = field
			air.wide = radius
			air.position = global_position
			cast.world.add_child(air)
		"circle":
			_do(Does.CIRCLE)
		"drop":
			# In a curve out of the hand, to come down where it should.
			var fall := sqrt(2.0 * PageCast.HAND / (PageCast.WEIGHT * ball.falls()))
			velocity = Vector3(place.x - start.x, 0, place.z - start.z) / fall
			velocity.y = (place.y - start.y) / fall
			_do(Does.FLY)
		_:
			_go()


## Off it goes: with a zap first, if there is one.
func _go() -> void:
	if group.orders.homing and nose == null and not group.orders.stays:
		_follow_nose()
	elif _jags.is_empty() and group.zaps > 0.0:
		_plan_zap()
		_do(Does.ZAP)
	elif nose:
		if group.speed <= 0.0:
			cast.keep(self)
		_do(Does.SEEK)
	elif group.speed > 0.0 and _on_from:
		velocity = _on_from * group.speed
		_do(Does.FLY)
	elif group.speed > 0.0:
		var goal := (group.beyond if _jags else group.goal) + (Vector3.ZERO if group.circles or group.turns else _off)
		velocity = PageCast.aimed(global_position, goal, group.speed, 0.0 if group.is_arrow else ball.falls())
		_do(Does.FLY)
	elif group.orders.stays:
		stay()
	elif ball.falls() > PageCast.FLOATS:
		velocity = Vector3.ZERO
		_do(Does.FLY)
	else:
		start = global_position
		place = start
		cast.keep(self)
		_do(Does.FLOAT)


# --- Round and round ------------------------------------------------------------------------

## The middle of its circle.
func centre() -> Vector3:
	var at := group.centre
	if is_instance_valid(group.circles):
		at = group.circles.middle() if group.circles is Thing else group.circles.global_position
		group.centre = at
	return at + Vector3.UP * PageCast.WAIST


## Clockwise seen from above. Walls draw it in.
func _circle(delta: float) -> void:
	var goes_off := group.zaps > 0.0 or group.speed > 0.0
	_round += delta / (group.turns[_which] * (0.5 if goes_off else 1.0))
	if _which == 0 and (ball.can("field") or ball.can("door")) and group.circles == cast.player:
		_face_the_blow(delta)
	elif _which == 0 and ball.can("chill") and group.circles == cast.player:
		Ice.keep_under(cast.player, cast)
	var middle := centre()
	var out := group.turn * Vector3(_off.x, 0, _off.z).normalized().rotated(Vector3.UP, -TAU * _round - group.swung)
	var full := Vector2(_off.x, _off.z).length()
	var level := middle + Vector3.UP * (_off.y + group.raised)
	var wall_there := Matter.current.ray(level, level + out * (full + radius), Matter.GROUND | Matter.BARRIER, group.fields())
	var room := maxf(level.distance_to(wall_there.position) - radius, TIGHT) if wall_there else full
	_out = move_toward(_out, minf(room, full), delta * 6.0)
	var before := global_position
	global_position = level + out * _out
	velocity = (global_position - before) / delta
	look.going = velocity
	if goes_off and _round >= 1.0:
		_go()


## Shields and doors whirl round to where something that is flung at the detective will come
## past.
func _face_the_blow(delta: float) -> void:
	var blow := Scent.first_blow(cast.player, _out)
	if blow == Vector3.INF:
		group.raised = move_toward(group.raised, 0.0, delta * 1.5)
		return
	var middle := centre()
	var angle := atan2(blow.z - middle.z, blow.x - middle.x)
	var turn := INF
	var rise := 0.0
	for other in group.balls:
		if not is_instance_valid(other) or not other.is_there():
			continue
		var off := other.global_position - middle
		var by := angle_difference(atan2(off.z, off.x), angle)
		var up := blow.y - other.global_position.y
		if absf(by) + absf(up) * 0.3 < absf(turn) + absf(rise) * 0.3:
			turn = by
			rise = up
	if turn < INF:
		group.swung += clampf(turn, -WHIRLS * delta, WHIRLS * delta)
		group.raised += clampf(rise, -LEAPS * delta, LEAPS * delta)


# --- There in a flash -----------------------------------------------------------------------

## A jagged way there, to the first thing that stops it. With Homing it goes round corners,
## and out of a door it goes straight on.
func _plan_zap() -> void:
	var points: Array[Vector3] = [global_position]
	var left := _left if _on_from else group.zaps
	var all_the_way := left
	var goals: Array = [group.goal + (Vector3.ZERO if group.turns else _off)]
	if _on_from:
		goals = [global_position + _on_from * left]
	elif nose and nose.wants:
		goals = nose.path().slice(1)
	for to: Vector3 in goals:
		var step := (to - points[-1]).limit_length(left)
		left -= step.length()
		points.append(points[-1] + step)
		if left <= 0.01:
			break
	if points.size() == 2:
		var hit := in_the_way(points[1] - points[0])
		if hit:
			points[1] = points[0] + (points[1] - points[0]) * hit.free
		_into = SpellDoor.on_the_way(points[0], points[1], radius)
		if _into and _into.cast == cast:
			_into = null
		if _into:
			points[1] = Geometry3D.get_closest_point_to_segment(_into.global_position, points[0], points[1])
			_left = all_the_way - points[0].distance_to(points[1])
	var far := all_the_way - left if points.size() > 2 else points[0].distance_to(points[1])
	var swing := JAG * clampf(far / 6.0, 0.25, 1.0) * (1.0 if points.size() == 2 else 0.5)
	var many := maxi(JAGS, ceili(far / 1.2))
	var past := 0.0
	var leg := 0
	for n in many + 1:
		while leg < points.size() - 2 and far * n / many > past + points[leg].distance_to(points[leg + 1]):
			past += points[leg].distance_to(points[leg + 1])
			leg += 1
		var way := points[leg].direction_to(points[leg + 1])
		var side := way.cross(Vector3.UP).normalized() if absf(way.y) < 0.95 else Vector3.RIGHT
		var off := side * randf_range(-1.0, 1.0) + side.cross(way) * randf_range(-0.7, 0.7)
		_jags.append(points[leg] + way * (far * n / many - past) + (off * swing if n > 0 and n < many else Vector3.ZERO))
	if ball.can("blow"):
		var gust := Gust.new()
		gust.speed = ball.strength("blow", size, power) * 0.7
		gust.way = points[0].direction_to(points[1])
		gust.position = global_position
		cast.world.add_child(gust)


func _zap() -> void:
	var many := _jags.size() - 1
	var before := floori(minf((_since - get_physics_process_delta_time()) / ZAPS, 1.0) * many)
	var now := floori(minf(_since / ZAPS, 1.0) * many)
	for n in range(maxi(before, 0), now):
		# It leaves a line of itself behind.
		var to := _jags[n + 1]
		# It strikes the first spell on its way, and is gone into it.
		var struck := on_the_way(_jags[n], to, radius, cast, true)
		if struck:
			to = Geometry3D.get_closest_point_to_segment(struck.global_position, _jags[n], to)
		var far := _jags[n].distance_to(to)
		if far > 0.02:
			var trail := SpellLook.beam(ball, radius * 1.1, far)
			cast.world.add_child(trail)
			trail.look_at_from_position(_jags[n], to, Vector3.UP if absf(_jags[n].direction_to(to).y) < 0.98 else Vector3.RIGHT)
			trail.length = far
			trail.leave(0.55)
		if struck:
			global_position = to
			struck.take_in(self)
			return
		if n > 0 and n <= TRAILS:
			var touch := Touch.of(self, {position = _jags[n], normal = Vector3.UP, collider = null})
			touch.share = TRAIL
			touch.is_trail = true
			touch.go()
	global_position = _jags[now]
	if _since < ZAPS:
		return
	reset_physics_interpolation()
	velocity = _jags[0 if nose == null else many - 1].direction_to(_jags[many]) * PageCast.THROWN
	if is_instance_valid(_into) and _into.to:
		var out := _into.to.make_room(_into.through(global_position, velocity, radius), radius, passes())
		if out:
			_into.skin.ring(global_position)
			_into.to.passed(out.at)
			global_position = out.at
			velocity = out.going
			_on_from = velocity.normalized()
			_into = null
			_jags.clear()
			_plan_zap()
			_since = 0.0
			return
	var hit := in_the_way(velocity.normalized() * (radius + 0.15))
	if hit:
		_meet(hit)
	else:
		_go()


# --- Through the air ------------------------------------------------------------------------

## Out of the hand to its place, and then up or down as slowly as it likes.
func _float(delta: float) -> void:
	var t := _since / DRIFTS
	if t < 1.0:
		global_position = start.lerp(place, 1.0 - (1.0 - t) ** 3)
	elif group.orders.homing and not group.orders.stays:
		_follow_nose()
	elif ball.falls() < 0.0:
		var up := Vector3.UP * -ball.falls() * 8.0 * delta
		if in_the_way(up).is_empty():
			global_position += up


func _fly(delta: float) -> void:
	if not group.is_arrow:
		velocity.y -= PageCast.WEIGHT * ball.falls() * delta
	look.going = velocity
	var step := velocity * delta
	if _goes_through(step):
		return
	var hit := in_the_way(step)
	if hit:
		global_position += step * (hit.free as float)
		_meet(hit)
		return
	if _meets_water(step):
		return
	_flown += step.length()
	global_position += step
	if _meet_another(global_position - step):
		return
	_tire()


## Into the door of another spell, and on from the other end.
func _goes_through(step: Vector3) -> bool:
	var door := SpellDoor.on_the_way(global_position, global_position + step, radius)
	if door == null or door.cast == cast:
		return false
	var out := door.to.make_room(door.through(global_position, velocity, radius), radius, passes())
	if out.is_empty():
		return false
	door.skin.ring(global_position)
	door.to.passed(out.at)
	global_position = out.at
	velocity = out.going
	reset_physics_interpolation()
	look.cut_tail()
	return true


## It stops where it should, and doesn't fly for ever.
func _tire() -> void:
	if _flown >= group.stops_at and ball.can("door") and not group.landed and not cast.plan.later.is_empty():
		# It opens here, in the air.
		cast.land(self, {position = global_position, normal = Vector3.ZERO, collider = null})
	elif _flown >= group.stops_at:
		stay()
	elif _flown > RANGE or _since > LONGEST or global_position.y < -12.0:
		end(0.3)


# --- After something ------------------------------------------------------------------------

func _follow_nose() -> void:
	if ball.can("field") and group.speed <= 0.0 and group.zaps <= 0.0:
		_do(Does.GUARD)
		return
	nose = SpellNose.new(self, group.scent if leads() else null)
	if velocity == Vector3.ZERO and group.speed > 0.0:
		velocity = global_position.direction_to(group.goal) * group.speed
	_do(Does.SEEK)


## It flies where its nose leads it, round corners too. A thrown one bends its way there,
## and one that floats takes its time, so that the detective can follow it.
func _seek(delta: float) -> void:
	var to := nose.next(delta)
	var is_thrown := group.speed > 0.0
	if group.zaps > 0.0 and _jags.is_empty():
		# First it finds out where to, and then it is there in a flash.
		if nose.is_searching() or nose.wants == null and _since < SpellNose.PATIENCE:
			return
		_plan_zap()
		_do(Does.ZAP)
		return
	if to == Vector3.INF:
		if is_thrown and (not nose.is_searching() or _since > SpellNose.PATIENCE):
			to = global_position + velocity
		elif is_thrown:
			return
		else:
			to = _at_heel()
	elif not is_thrown and is_instance_valid(cast.clock):
		# It lives for as long as it takes to get there.
		cast.clock.at_least(3.0)
	var wanted := global_position.direction_to(to)
	var heading := velocity.normalized() if velocity.length() > 0.05 else wanted
	var off := heading.angle_to(wanted)
	if off > 0.001 and wanted != Vector3.ZERO:
		var axis := heading.cross(wanted)
		heading = heading.rotated(axis.normalized() if axis.length() > 0.001 else Vector3.UP, minf((TURNS if is_thrown else NIMBLE) * delta, off))
	var fast := group.speed if is_thrown else HOUND
	if is_thrown:
		# No faster than it can take this bend and the next.
		fast = clampf(minf(nose.keeps_to(TURNS), TURNS * global_position.distance_to(to) / (2.0 * sin(clampf(off, 0.05, PI / 2.0)))), HOUND, fast)
	if not is_thrown and nose.wants == null:
		fast *= clampf(global_position.distance_to(to) * 1.5, 0.0, 1.0)
	velocity = heading * fast
	look.going = velocity if is_thrown else Vector3.ZERO
	if nose.wants and global_position.distance_to(nose.wants.at()) < radius + 0.12 + (nose.wants.thing.half_size() * 0.5 if nose.wants.thing else 0.0):
		_get_there({position = nose.wants.at(), normal = Vector3.UP, collider = nose.wants.thing})
		return
	var step := velocity * delta
	var hit := in_the_way(step)
	if hit:
		global_position += step * (hit.free as float)
		if nose.touches(hit):
			_get_there(hit)
		elif is_thrown and (nose.wants == null or heading.dot(hit.normal) < -HEAD_ON):
			_meet(hit)
		else:
			_slide_past(hit, step, delta)
		return
	if is_thrown and _meets_water(step):
		return
	_blocked = 0.0
	global_position += step
	if _meet_another(global_position - step):
		return
	if is_thrown:
		_flown += step.length()
		_tire()


## A shield that floats at the detective's shoulder, until something is flung at them. Then
## it gets in between. Its body does the rest.
func _guard(delta: float) -> void:
	var blow := Scent.first_blow(cast.player, GUARDS_AT + radius)
	var to := _at_heel() if blow == Vector3.INF else blow
	var fast := HOUND * 1.4 if blow == Vector3.INF else GUARDS
	# Not all of them in the same place.
	to += cast.player.facing().cross(Vector3.UP) * (_which - (group.spots.size() - 1) / 2.0) * radius * 1.9
	var step := (to - global_position).limit_length(fast * delta)
	velocity = step / delta
	var hit := in_the_way(step) if step.length() > 0.0001 else {}
	if hit and not hit.collider is Thing:
		step = step.slide(hit.normal)
		if in_the_way(step):
			return
	global_position += step


## With nothing to go for, it stays at the detective's shoulder like a dog at heel.
func _at_heel() -> Vector3:
	return cast.player.global_position + Vector3.UP * 1.35 + cast.player.facing().cross(Vector3.UP) * 0.75


## Something is in the way, so it slides along that.
func _slide_past(hit: Dictionary, step: Vector3, delta: float) -> void:
	var along := step.slide(hit.normal)
	if along.length() > 0.001 and in_the_way(along).is_empty():
		global_position += along
	else:
		global_position += hit.normal * 0.01
	_blocked += delta
	if _blocked > STUBBORN:
		_blocked = 0.0
		nose.give_up()


## It gives everything to what it was after. With more than one Homing it goes on.
func _get_there(hit: Dictionary) -> void:
	if nose.arrive():
		cast.pass_on(self, hit)
		_since = 0.0
		# Back the way it came, and round to the next one.
		velocity = -velocity * 0.4
	else:
		cast.land(self, hit)


## It stays where it is until something it wants comes near, and then goes for it. In a
## wall, the nearest ball goes.
func _lie_in_wait(delta: float) -> void:
	_since_sniff += delta
	if _since_sniff < SpellNose.SNIFFS or not leads() and group.how != "circle":
		return
	_since_sniff = 0.0
	var hound := self
	var found := Scent.nearest(ball, global_position, Scent.NEAR + global_position.distance_to(group.spots[0]) * float(group.how != "circle"), cast.claimed(), cast.player)
	if found == null:
		return
	for other in group.balls:
		if is_instance_valid(other) and other.is_there() and other.global_position.distance_to(found.at()) < hound.global_position.distance_to(found.at()):
			hound = other
	hound.pounce(found)


## Out of its place, and after something.
func pounce(at: Scent) -> void:
	var homing := group.orders.homing
	if is_instance_valid(wall):
		wall.lose(self)
	_go_alone()
	group.orders.homing = homing
	group.speed = POUNCES
	nose = SpellNose.new(self, at)
	# Up off the ground first.
	velocity = (global_position.direction_to(at.at()) + Vector3.UP * 0.6).normalized() * POUNCES
	_do(Does.SEEK)


## The sea and the tarn stop everything but stone, which goes under with a splash.
func _meets_water(step: Vector3) -> bool:
	var to := global_position + step
	var level := Matter.current.water_top(to)
	if _is_under or level < -100.0 or to.y - radius * 0.4 > level or step.y > 0.0:
		return false
	var there := Vector3(to.x, level, to.z)
	if ball.has("earth") and not ball.can("dust"):
		_is_under = true
		velocity *= SINKS
		cast.world.add_child(Shapes.sparks(there, SpellLook.TONES.water[1], 34, 3.0 + radius * 4.0, 0.8, 0.05 + radius * 0.06, 9.0))
		cast.world.add_child(Shapes.dust_ring(there, SpellLook.TONES.water[0], 0.6 + radius * 2.0, 14))
		return false
	_meet({position = there, normal = Vector3.UP, collider = null, open_water = true})
	return true


## The size of what it feels its way with.
func feels() -> float:
	return maxf(radius * FEELS, 0.02)


## The bodies that don't stop it.
func passes() -> Array[RID]:
	return _feeler.exclude


## What it would run into on the way: {position, normal, collider, free}, or empty.
func in_the_way(step: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	(_feeler.shape as SphereShape3D).radius = feels()
	_feeler.transform = Transform3D(Basis.IDENTITY, global_position)
	_feeler.motion = step
	var free := space.cast_motion(_feeler)
	if free.is_empty() or free[1] >= 1.0:
		return {}
	_feeler.transform.origin += step * free[1] + step.normalized() * 0.01
	var touch := space.get_rest_info(_feeler)
	if touch.is_empty():
		return {}
	return {position = touch.point, normal = touch.normal, collider = instance_from_id(touch.collider_id), free = free[0]}


## With earth in it, a door goes through a wall and opens on the other side of it.
func _sink() -> void:
	var t := minf(_since * BORES / maxf(start.distance_to(_far_side.position), 0.01), 1.0)
	global_position = start.lerp(_far_side.position, t)
	if t >= 1.0:
		velocity = _far_side.normal * 3.0
		_shed_stone(_far_side)
		cast.land(self, _far_side)


func _shed_stone(from: Dictionary) -> void:
	var tones: Array = SpellLook.TONES.earth
	cast.world.add_child(Shapes.clods(from.position + from.normal * 0.1, tones[1], 12, 0.09, 2.4))
	cast.world.add_child(Shapes.smoke(from.position + from.normal * 0.15, tones[0], 7, 0.35 + radius, 0.5, 0.9))


## A ball that breaks is a lot of work, so when many arrive in one moment the last of them
## wait for the next.
static func _may_break() -> bool:
	if _broke_at != Engine.get_physics_frames():
		_broke_at = Engine.get_physics_frames()
		_broken = 0
	_broken += 1
	return _broken <= BREAKS


func _meet(hit: Dictionary) -> void:
	if ball.can("passage") and _far_side.is_empty():
		_far_side = SpellDoor.far_side(hit)
		if _far_side:
			start = global_position
			look.going = Vector3.ZERO
			_shed_stone(hit)
			_do(Does.SINK)
			return
	if hit.collider is Ward and _bounced < BOUNCES:
		_bounced += 1
		hit.collider.touched(hit.position, 1.0)
		velocity = velocity.bounce(hit.normal)
		return
	if hit.collider is SpellWall:
		var other: SpellBall = hit.collider.nearest(hit.position)
		if other and other.cast != cast:
			other.take_in(self)
			return
	if not _may_break():
		return
	if hit.collider is Thing:
		var thing: Thing = hit.collider
		thing.sleeping = false
		if ball.can("field") and ball.kinds() == 1 and not group.is_arrow and thing.mass <= field.strength():
			# With nothing in it to give, it takes along whatever is in its way.
			field.shove(thing, velocity)
			_feeler.exclude = _feeler.exclude + [thing.get_rid()]
			return
		if group.is_arrow and ball.can("blow") and _pierced < PIERCES:
			# Wind goes right through, and on to the next.
			_pierced += 1
			thing.apply_central_impulse(velocity.normalized() * minf(thing.mass * 5.0, ball.strength("blow", size, power) * 0.35))
			_feeler.exclude = _feeler.exclude + [thing.get_rid()]
			_pass_through(hit)
			return
		# It hits with its own weight, and no harder than would send it flying. Water only
		# splashes into something that can hold it.
		var hard := 0.03 if ball.can("soak") and thing.facts.has("litres") else 0.3
		thing.apply_impulse(velocity.normalized() * minf(ball.mass() * velocity.length() * hard, thing.mass * 5.0), hit.position - thing.global_position)
	cast.land(self, hit)


## It gives what it has to something on the way, and flies on.
func _pass_through(hit: Dictionary) -> void:
	var touch := Touch.of(self, hit)
	touch.only = hit.collider
	touch.is_trail = true
	touch.share = 0.5
	touch.go()


# --- Where it stops -------------------------------------------------------------------------

## It stays where it is now, also in the air. An arrow goes into what it hit, and goes
## where that goes.
func stay(hit := {}) -> void:
	if hit and group.is_arrow:
		global_position = hit.position - velocity.normalized() * radius * 0.2
		if hit.collider is Thing:
			stuck_in = hit.collider
			_stuck_at = stuck_in.global_transform.affine_inverse() * global_transform
			if is_instance_valid(field):
				field.wrap(hit.collider)
			elif ball.can("hide") and not stuck_in.freeze:
				# Its shadow can't move, so it can't either, not even in the air.
				pinned = stuck_in
				pinned.freeze = true
	elif hit:
		global_position = hit.position + hit.normal * radius * 0.9
	_on = hit
	velocity = Vector3.ZERO
	look.going = Vector3.ZERO
	_do(Does.STAND)
	if ball.is_rock() and not stuck_in:
		wall = SpellWall.around(self)
	cast.keep(self)


## Goes out, wherever it is.
func end(seconds := 0.12) -> void:
	if _is_gone:
		return
	_is_gone = true
	leave_beams()
	if is_instance_valid(pinned) and pinned.is_inside_tree():
		pinned.freeze = false
		pinned.sleeping = false
	if is_inside_tree() and is_instance_valid(look):
		look.reparent(cast.world)
		look.leave(seconds)
	if is_instance_valid(wall):
		wall.lose(self)
	if is_instance_valid(field) and field.get_parent() == self:
		field.reparent(cast.world)
		field.leave()
	queue_free()


func leave_beams() -> void:
	for part in get_children():
		if part is SpellLaser:
			part.leave()


## Gives as much light as what is in it.
func _shine() -> void:
	if _light:
		_light.color = look.glow_color
		_light.energy = look.glow * minf(sqrt(sqrt(group.spots.size())), 1.6)
		_light.reach = 4.0 + 3.0 * sqrt(radius) + 1.5 * look.glow


func _set_radius(value: float) -> void:
	radius = value
	if look:
		look.radius = value * (FILLS if group.how == "stand" and group.spots.size() > 1 and not is_block() else 1.0)
	_shine()
	if is_instance_valid(wall):
		wall.resize(self)


# --- Two that meet ----------------------------------------------------------------------------

## Whatever shapes two spells have, they set each other off where they are in one place.
## Something thrown, shot or sent, a zap, one that seeks, one that circles and one that
## stays all go by this. What is solid has a body as well, and stops a thrown one like
## anything else, and an open door lets through what is on the move.
##
## What moves goes into what it meets: a thrown one into one that circles, and that into
## one that stays. Of two that move alike, the one that came later goes into the one that
## was there first. `from` is where it was a tick ago, so that nothing fast slips through
## something thin.
func _meet_another(from: Vector3) -> bool:
	if goes():
		for beam in SpellLaser.all:
			if not _crossed.has(beam) and beam.ball.cast != cast and not ball.holds(beam.ball.ball) and beam.crosses(from, global_position, radius):
				# It takes along what the beam is made of.
				_crossed.append(beam)
				mix(beam.ball.ball, beam.ball.power)
	var other := on_the_way(from, global_position, radius, cast, _restless() > 0)
	if other == null or other._restless() > _restless():
		# What moves more comes to this one by itself.
		return false
	if _restless() > other._restless() or other._age >= _age:
		other.take_in(self)
	else:
		take_in(other)
	return true


## How much it is on the move: 2 if it flies, 1 if it goes round or goes along with them,
## and 0 if it stays where it was put.
func _restless() -> int:
	return 2 if is_moving() else 1 if goes() or _does == Does.FOLLOW else 0


## One that stays where it is looks now and then, and one that goes round all the time. A
## beam looks for itself, all along its length.
func _look_about(delta: float) -> void:
	if group.how == "hand" or is_instance_valid(wall) and wall.is_moving():
		# A wall that is on its way up meets what is there when it has come.
		return
	_since_look += delta
	if _since_look >= (0.0 if _restless() > 0 else LOOKS):
		_since_look = 0.0
		_meet_another(global_position)


## The ball of another spell that is nearest to `from` on the way to `to`, for something
## this wide. `but` is the spell that is asking. With `through_doors` an open door that it
## fits through is no meeting, and without `with_walls` a piece of a wall is none, because
## that is run into.
static func on_the_way(from: Vector3, to: Vector3, wide: float, but: PageCast, through_doors := false, with_walls := true) -> SpellBall:
	var found: SpellBall = null
	var nearest := INF
	var is_still := from.is_equal_approx(to)
	for other in all:
		if other.cast == but or other._is_gone or other._does == Does.FORM or other.group.how == "hand" or is_instance_valid(other.wall) and other.wall.is_moving():
			continue
		var at := other.global_position
		var on := from if is_still else Geometry3D.get_closest_point_to_segment(at, from, to)
		# The first on the way, or the nearest for something that stays where it is.
		var far := at.distance_squared_to(from) if is_still else on.distance_squared_to(from)
		if on.distance_to(at) > (wide + other.radius) * 0.85 or far >= nearest:
			continue
		if not with_walls and is_instance_valid(other.wall):
			continue
		if through_doors:
			var door := SpellDoor.made_by(other)
			if door and door.to and door.fits(wide):
				continue
		nearest = far
		found = other
	return found


## They become one, with everything that was in both.
func take_in(other: SpellBall) -> void:
	var was_heavy := maxf(ball.mass(), 0.3)
	var other_heavy := maxf(other.ball.mass(), 0.3)
	var what := other.ball
	var pushed := other.velocity
	if not (is_block() and group.spots.size() > 1):
		# A piece of a wall has no room to.
		grow_to(minf(pow(radius ** 3 + other.radius ** 3, 1.0 / 3.0), 4.0))
	if group.balls.size() == 1 and is_instance_valid(cast.clock):
		cast.clock.at_least(ball.join(what).lives(other.group.orders.stays, other.group.orders.linger))
	other.end(0.05)
	if is_moving():
		velocity = (velocity * was_heavy + pushed * other_heavy) / (was_heavy + other_heavy)
	mix(what, other.power)


## More goes into it, and it does what all of that does together.
func mix(what: Ball, its_power: float) -> void:
	var made := ball.makes_with(what)
	var shown := LookReaction.burst(ball, what, made, radius, global_position)
	if shown:
		cast.world.add_child(shown)
	if made and Engine.get_physics_frames() - _told_at > TELLS * Engine.physics_ticks_per_second:
		# What the two of them are now, and the rarest thing that comes of it.
		_told_at = Engine.get_physics_frames()
		cast.say(BookPages.name_of(ball.join(what)), Ball.DOES[made[0]].says)
	ball = ball.join(what)
	power = maxf(power, its_power)
	look.ball = ball
	_put_in_a_field()
	_shine()
	for part in get_children():
		if part is SpellLaser:
			part.change()
	if is_moving():
		return
	if is_instance_valid(wall):
		if ball.is_rock() and not ball.can("molten") and not ball.can("mud"):
			return
		# It can't hold up any more, so it runs out and leaves a hole.
		wall.lose(self)
		_leave_wall()
	elif ball.is_rock() and _does == Does.STAND:
		wall = SpellWall.around(self)


func _leave_wall() -> void:
	_go_alone()
	group.landed = true
	velocity = group.turn * Vector3.BACK * 0.6
	_do(Does.FLY)


## From now on it is a group by itself.
func _go_alone() -> void:
	wall = null
	look.be_a_ball()
	leave_beams()
	if get_parent() != cast.world:
		reparent(cast.world)
	var alone := PageCast.Group.new()
	alone.orders = PagePlan.Orders.new()
	alone.radius = radius
	alone.turn = group.turn
	alone.landed = group.landed
	alone.spots.append(global_position)
	alone.balls.append(self)
	group = alone
	_which = 0
