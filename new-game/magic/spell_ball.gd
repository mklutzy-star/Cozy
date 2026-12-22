class_name SpellBall
extends Node3D
## One ball of a spell in the world. The page tells it what to do, one thing after
## another. It feels its way ahead with a ball a little smaller than itself, so that it
## can't go through anything.

enum Does {FORM, CIRCLE, ZAP, FLY, FLOAT, STAND, FOLLOW}

const STOPS := Matter.GROUND | Matter.SMALL | Matter.BIG | Matter.BARRIER | Matter.SHELL
const FEELS := 0.8
## Seconds it takes to form, to float to its place, and to zap.
const FORMS := 0.22
const DRIFTS := 0.5
const ZAPS := 0.12
## How far a zap swings out, and into how many pieces it breaks.
const JAG := 0.42
const JAGS := 8
## Metres after which it is gone.
const RANGE := 45.0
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
## Points along a zap where it leaves some of itself, and how much of it in each.
const TRAILS := 6
const TRAIL := 0.12
## How much of its speed is left to stone that falls into the sea.
const SINKS := 0.35
## Side by side they look this much bigger, so that a wall of them has no gaps.
const FILLS := 1.18

static var all: Array[SpellBall] = []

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
## What it is stuck in.
var stuck_in: Node3D

var _does := Does.FORM
## Which one of its group it is.
var _which := 0
## From the middle of its group, or of its circle.
var _off := Vector3.ZERO
var _age := 0.0
## Seconds that it has been doing what it does now.
var _since := 0.0
var _flown := 0.0
var _bounced := 0
## How far round, and how far out, it is on its circle.
var _round := 0.0
var _out := 0.0
var _jags: Array[Vector3] = []
var _stuck_at := Transform3D.IDENTITY
## The size it had when it settled down.
var _base := 0.0
var _moment := PageCast.MOMENT
var _is_gone := false
## What it lies on or sticks to: {position, normal, collider}, once that is known.
var _on := {}
var _since_touch := 0.0
var _touches := 0
var _since_blown := 1.0
var _pierced := 0
var _is_under := false
## The light it gives, if it is the one of its group that has it.
var _light: Glow
var _feeler := PhysicsShapeQueryParameters3D.new()


func _init(of: PageCast = null, its_group: PageCast.Group = null, which := 0) -> void:
	cast = of
	group = its_group
	_which = which
	ball = of.plan.ball
	power = of.plan.power(group.landed)
	size = of.plan.size_after() if group.landed else of.plan.first.size
	_since_touch = -0.06 * (which % 4)
	look = SpellLook.new(ball, group.radius)
	radius = group.radius
	_base = radius
	look.arrow = group.is_arrow or group.zaps > 0.0
	look.strong = mini(of.plan.first.strong + (of.plan.later.strong if group.landed else 0), 3)
	_feeler.shape = SphereShape3D.new()
	_feeler.collision_mask = STOPS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON


func _enter_tree() -> void:
	all.append(self)


func _ready() -> void:
	add_child(look)
	look.scale = Vector3.ONE * 0.01
	if _which == floori(group.spots.size() / 2.0):
		# One light for all of them, or a wall of fire would take every lamp there is.
		_light = Glow.new()
		add_child(_light)
		_shine()
	if group.how == "circle":
		_off = group.turn.inverse() * (place - _centre())
		_out = Vector2(_off.x, _off.z).length()
	else:
		_off = place - group.middle()
	if radius < KEYHOLE:
		# Shut doors and shutters don't stop it.
		_feeler.exclude = DoorsAndWindows.all.map(func(those: DoorsAndWindows) -> RID: return those.get_rid())
	if not wall:
		global_transform = Transform3D(group.turn, start)
		reset_physics_interpolation()


func _exit_tree() -> void:
	all.erase(self)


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
		Does.FLOAT:
			_float(delta)
		Does.FOLLOW:
			global_position = cast.player.model.right_hand.global_position + cast.player.facing() * 0.2
	if _is_gone:
		return
	if stuck_in:
		if is_instance_valid(stuck_in) and stuck_in.is_inside_tree():
			global_transform = stuck_in.global_transform * _stuck_at
		else:
			end()
			return
	if is_there():
		_live(delta)


func is_there() -> bool:
	return _does in [Does.CIRCLE, Does.FLOAT, Does.STAND, Does.FOLLOW] and not _is_gone


## How many times it has gone round so far.
func turned() -> float:
	return _round


func is_moving() -> bool:
	return _does in [Does.ZAP, Does.FLY] and not _is_gone


## What goes on for as long as it is there.
func _live(delta: float) -> void:
	if group.orders.linger and (wall == null or group.balls.size() < 2) and is_instance_valid(cast.clock) and cast.clock.lasts < INF:
		radius = _base * (1.0 + LINGERS * (1.0 - cast.clock.left() / cast.clock.lasts))
	_since_touch += delta
	if _since_touch > Touch.EVERY and group.how != "hand" and not (wall and wall.is_moving()):
		_since_touch = 0.0
		_brush()
	if _light and ball.can("blow"):
		_breathe(delta)
	if group.landed or cast.plan.later.is_empty() or _which != 0:
		return
	_moment -= delta
	if _moment <= 0.0:
		_moment = INF
		cast.go_on_from(group)


## How far off its heat is felt, in metres. 0 without fire in it.
func warms() -> float:
	return radius * 1.4 + 0.4 if ball.has("fire") and _does != Does.FORM and group.how != "hand" else 0.0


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


## What is under it, or what it stuck to. In the air it is only where it is.
func _lies_on() -> Dictionary:
	if _on and (_on.has("open_water") or is_instance_valid(_on.collider)):
		return _on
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
		middle = _centre()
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
	create_tween().tween_property(self, "radius", wide, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
	if _jags.is_empty() and group.zaps > 0.0:
		_plan_zap()
		_do(Does.ZAP)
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

func _centre() -> Vector3:
	var at := group.centre
	if is_instance_valid(group.circles):
		at = group.circles.middle() if group.circles is Thing else group.circles.global_position
		group.centre = at
	return at + Vector3.UP * PageCast.WAIST


## Clockwise seen from above. Walls draw it in.
func _circle(delta: float) -> void:
	var goes := group.zaps > 0.0 or group.speed > 0.0
	_round += delta / (group.turns[_which] * (0.5 if goes else 1.0))
	var centre := _centre()
	var out := group.turn * Vector3(_off.x, 0, _off.z).normalized().rotated(Vector3.UP, -TAU * _round)
	var full := Vector2(_off.x, _off.z).length()
	var level := centre + Vector3.UP * _off.y
	var wall_there := Matter.current.ray(level, level + out * (full + radius), Matter.GROUND | Matter.BARRIER)
	var room := maxf(level.distance_to(wall_there.position) - radius, TIGHT) if wall_there else full
	_out = move_toward(_out, minf(room, full), delta * 6.0)
	var before := global_position
	global_position = level + out * _out
	velocity = (global_position - before) / delta
	look.going = velocity
	if goes and _round >= 1.0:
		_go()


# --- There in a flash -----------------------------------------------------------------------

## A jagged way there, to the first thing that stops it.
func _plan_zap() -> void:
	var to := group.goal + (Vector3.ZERO if group.turns else _off)
	var way := (to - global_position).limit_length(group.zaps)
	var step := way
	var hit := _in_the_way(step)
	if hit:
		step *= hit.free
	var side := way.cross(Vector3.UP).normalized() if absf(way.normalized().y) < 0.95 else Vector3.RIGHT
	var swing := JAG * clampf(step.length() / 6.0, 0.25, 1.0)
	for n in JAGS + 1:
		var along := float(n) / JAGS
		var off := side * randf_range(-1.0, 1.0) + side.cross(way.normalized()) * randf_range(-0.7, 0.7)
		_jags.append(global_position + step * along + (off * swing if n > 0 and n < JAGS else Vector3.ZERO))
	if ball.can("blow"):
		var gust := Gust.new()
		gust.speed = ball.strength("blow", size, power) * 0.7
		gust.way = step.normalized()
		gust.position = global_position
		cast.world.add_child(gust)


func _zap() -> void:
	var before := floori(minf((_since - get_physics_process_delta_time()) / ZAPS, 1.0) * JAGS)
	var now := floori(minf(_since / ZAPS, 1.0) * JAGS)
	for n in range(maxi(before, 0), now):
		# It leaves a line of itself behind.
		var far := _jags[n].distance_to(_jags[n + 1])
		var trail := SpellLook.beam(ball, radius * 1.1, far)
		cast.world.add_child(trail)
		trail.look_at_from_position(_jags[n], _jags[n + 1], Vector3.UP if absf(_jags[n].direction_to(_jags[n + 1]).y) < 0.98 else Vector3.RIGHT)
		trail.length = far
		trail.leave(0.55)
		if n > 0 and n <= TRAILS:
			var touch := Touch.of(self, {position = _jags[n], normal = Vector3.UP, collider = null})
			touch.share = TRAIL
			touch.is_trail = true
			touch.go()
	global_position = _jags[now]
	if _since < ZAPS:
		return
	reset_physics_interpolation()
	velocity = (_jags[JAGS] - _jags[0]).normalized() * PageCast.THROWN
	var hit := _in_the_way(velocity.normalized() * (radius + 0.15))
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
	elif ball.falls() < 0.0:
		var up := Vector3.UP * -ball.falls() * 8.0 * delta
		if _in_the_way(up).is_empty():
			global_position += up


func _fly(delta: float) -> void:
	if not group.is_arrow:
		velocity.y -= PageCast.WEIGHT * ball.falls() * delta
	look.going = velocity
	var step := velocity * delta
	var hit := _in_the_way(step)
	if hit:
		global_position += step * (hit.free as float)
		_meet(hit)
		return
	if _meets_water(step):
		return
	_flown += step.length()
	global_position += step
	if _meet_another():
		return
	if _flown >= group.stops_at:
		stay()
	elif _flown > RANGE or global_position.y < -12.0:
		end(0.3)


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


## What it would run into on the way: {position, normal, collider, free}, or empty.
func _in_the_way(step: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	(_feeler.shape as SphereShape3D).radius = maxf(radius * FEELS, 0.02)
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


func _meet(hit: Dictionary) -> void:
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
	if hit.collider is Thing:
		var thing: Thing = hit.collider
		thing.sleeping = false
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
	elif hit:
		global_position = hit.position + hit.normal * radius * 0.9
	_on = hit
	velocity = Vector3.ZERO
	look.going = Vector3.ZERO
	_do(Does.STAND)
	if ball.is_solid() and not stuck_in:
		wall = SpellWall.around(self)
	cast.keep(self)


## Goes out, wherever it is.
func end(seconds := 0.12) -> void:
	if _is_gone:
		return
	_is_gone = true
	leave_beams()
	if is_inside_tree() and is_instance_valid(look):
		look.reparent(cast.world)
		look.leave(seconds)
	if is_instance_valid(wall):
		wall.lose(self)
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
		look.radius = value * (FILLS if group.how == "stand" and group.spots.size() > 1 else 1.0)
	_shine()
	if is_instance_valid(wall):
		wall.resize(self)


# --- Two that meet ----------------------------------------------------------------------------

## Something thrown runs into another one that is only air, light or water. What is
## solid has a body, and stops it like anything else.
func _meet_another() -> bool:
	for other in all:
		if other.cast != cast and not other._is_gone and other._does != Does.FORM and other.global_position.distance_to(global_position) < (radius + other.radius) * 0.85:
			other.take_in(self)
			return true
	return false


## They become one, with everything that was in both.
func take_in(other: SpellBall) -> void:
	var was_heavy := maxf(ball.mass(), 0.3)
	var other_heavy := maxf(other.ball.mass(), 0.3)
	var what := other.ball
	var pushed := other.velocity
	grow_to(minf(pow(radius ** 3 + other.radius ** 3, 1.0 / 3.0), 4.0))
	if group.balls.size() == 1 and is_instance_valid(cast.clock):
		cast.clock.at_least(ball.join(what).lives(other.group.orders.stays, other.group.orders.linger))
	other.end(0.05)
	if is_moving():
		velocity = (velocity * was_heavy + pushed * other_heavy) / (was_heavy + other_heavy)
	mix(what, other.power)


## More goes into it, and it does what all of that does together.
func mix(what: Ball, its_power: float) -> void:
	cast.world.add_child(Shapes.flash(global_position, PageMarks.mixed(what), 1.6, 4.0, 0.3))
	cast.world.add_child(Shapes.sparks(global_position, PageMarks.mixed(what, "pale"), 14, 2.6, 0.45, 0.04, 2.0))
	ball = ball.join(what)
	power = maxf(power, its_power)
	look.ball = ball
	_shine()
	if is_moving():
		return
	if is_instance_valid(wall):
		if ball.is_solid() and not ball.can("molten") and not ball.can("mud"):
			return
		# It can't hold up any more, so it runs out and leaves a hole.
		wall.lose(self)
		_leave_wall()
	elif ball.is_solid() and _does == Does.STAND:
		wall = SpellWall.around(self)


func _leave_wall() -> void:
	wall = null
	reparent(cast.world)
	var alone := PageCast.Group.new()
	alone.orders = PagePlan.Orders.new()
	alone.radius = radius
	alone.turn = group.turn
	alone.landed = true
	alone.balls.append(self)
	group = alone
	_which = 0
	velocity = alone.turn * Vector3.BACK * 0.6
	_do(Does.FLY)
