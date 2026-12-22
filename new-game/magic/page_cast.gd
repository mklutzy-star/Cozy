class_name PageCast
extends RefCounted
## One casting of a page. It works out where every ball goes, makes them, and keeps the
## clock of what stays. Working it out changes nothing, so the outlines are made with it
## too, while Cast is held.

## Where things leave the hand: this high above the feet, and this far ahead.
const HAND := 1.2
const FROM := 0.6
## Without a symbol to send it off, it ends up this far ahead.
const AHEAD := 1.2
## How far off something can be put in its place.
const REACH := 8.0
## Metres a second for a push, for each further one the same way, and for an arrow.
const THROWN := 12.0
const HARDER := 5.0
const ARROW := 30.0
## Seconds between two arrows the same way.
const APART := 0.12
const WEIGHT := 9.8
## A ball that falls less than this floats.
const FLOATS := 0.12
const SOLID := Matter.GROUND | Matter.BIG

var plan: PagePlan
var player: Player
## What the balls are put into.
var world: Node3D
var market: Market
## Runs while something of it stands or floats.
var clock: LastingSpell
## What stands or floats.
var _kept: Array[SpellBall] = []


## Balls that are made together and do the same.
class Group:
	var orders: PagePlan.Orders
	var radius := Ball.RADIUS
	## "stand", "float", "drop", "throw" or "arrow".
	var how := "drop"
	## Which way it faces: ahead is -z.
	var turn := Basis.IDENTITY
	## The middle of every ball in the world: where it stands, where it floats or falls
	## from, or where it sets out.
	var spots: Array[Vector3] = []
	## Which row each one is in, from the bottom.
	var rows: Array[int] = []
	## The room each ball has in a wall.
	var cell := Vector3.ZERO
	## It stands on something, and not in the air.
	var on_ground := false
	var velocity := Vector3.ZERO
	## Seconds before it sets out.
	var after := 0.0
	## It stops after this many metres.
	var stops_at := INF
	## True for what happens once the first ones have landed.
	var landed := false

	func middle() -> Vector3:
		var sum := Vector3.ZERO
		for spot in spots:
			sum += spot
		return sum / spots.size()


func _init(of: PagePlan, by: Player, home: Node3D, its_market: Market) -> void:
	plan = of
	player = by
	world = home
	market = its_market


# --- Where everything goes --------------------------------------------------------------

## Everything that this page would do for this aim: {at, groups, label, things}.
func look(aim: Aim) -> Dictionary:
	var orders := plan.first
	var turn := Basis(Vector3.UP, atan2(-aim.way.x, -aim.way.z))
	var found := {things = [] as Array[Thing], at = aim.point, groups = [] as Array[Group], label = ""}
	if orders.goes():
		var far := 25.0 if orders.bolts else 14.0
		var struck := aim.pick(far, func(thing: Thing) -> bool: return not thing.id in SpellBook.TOO_SMALL)
		if struck:
			found.things.append(struck)
			found.at = struck.middle()
		if not struck and aim.hit.is_empty():
			# Into the air: with Stasis it stops where it can still be seen.
			found.at = aim.feet + Vector3.UP * HAND + aim.way * (REACH * 1.5)
		found.groups = _sent(orders, plan.first.size, aim.feet + Vector3.UP * HAND, turn, found.at)
		var it := "it" if found.groups.size() == 1 else "them"
		var there := "at the %s" % (struck.facts.name as String).to_lower() if struck else "here"
		found.label = "%s %s %s" % ["Shoot" if orders.bolts else "Throw", it, there]
	elif orders.stays or orders.up > 1:
		found.groups.append(_placed(orders, plan.first.size, aim, turn, found))
		found.at = found.groups[0].middle()
	else:
		var group := _let_go(orders, plan.first.size, aim.feet, turn)
		found.groups.append(group)
		found.at = group.middle()
		found.label = "Drop it here" if group.how == "drop" else "Let it float here"
	return found


## Whatever has to go: one group for each way, and one for each arrow.
func _sent(orders: PagePlan.Orders, size: int, from: Vector3, turn: Basis, goal: Vector3) -> Array[Group]:
	var all: Array[Group] = []
	var shots := orders.shots()
	var set_out := plan.places(orders, size, PagePlan.groups(orders))
	var fit: Vector3i = set_out.fit
	var radius: float = set_out.radius
	var tall := (fit.y - 1) * radius * 1.9
	for way in shots:
		var is_arrow := orders.bolts.has(way)
		var hard: int = orders.pushes.get(way, 0) - (0 if is_arrow else 1)
		var speed := (ARROW if is_arrow else THROWN) + HARDER * hard
		var out := turn * Basis(Vector3.UP, -PagePlan.angle(way))
		var there := from + Basis(Vector3.UP, -PagePlan.angle(way)) * (goal - from)
		var start := _clear(from, from + out * Vector3.FORWARD * (FROM + maxf(radius - Ball.RADIUS, 0.0)), radius)
		# A wall of them starts just above the ground.
		start.y = maxf(start.y - tall / 2.0, _ground(start, from.y - HAND) + radius * 1.1)
		for n in shots[way]:
			var group := _group(set_out, orders, start, out)
			group.how = "arrow" if is_arrow else "throw"
			group.after = n * APART
			group.velocity = _throw(group.middle(), there, speed, 0.0 if is_arrow else plan.ball.falls())
			if orders.stays and (is_arrow or plan.ball.falls() < FLOATS):
				group.stops_at = maxf(group.middle().distance_to(there), 1.0)
			all.append(group)
	return all


## What only leaves the hand. It drops in front of the detective, or floats there.
func _let_go(orders: PagePlan.Orders, size: int, feet: Vector3, turn: Basis) -> Group:
	var set_out := plan.places(orders, size)
	var radius: float = set_out.radius
	var hand := feet + Vector3.UP * HAND
	var middle := feet + Vector3.UP * maxf(HAND, radius + 0.15) + turn * Vector3.FORWARD * maxf(AHEAD, radius + 0.55)
	var group := _group(set_out, orders, middle, turn)
	group.how = "float" if plan.ball.falls() < FLOATS else "drop"
	for n in group.spots.size():
		group.spots[n] = _clear(hand, group.spots[n], radius)
	return group


## What stands where it is put, or rises out of the ground.
func _placed(orders: PagePlan.Orders, size: int, aim: Aim, turn: Basis, found: Dictionary) -> Group:
	var set_out := plan.places(orders, size)
	var radius: float = set_out.radius
	var is_wall := orders.up > 1 and orders.across > 1
	var ahead := turn * Vector3.FORWARD
	var under := Vector2(aim.point.x - aim.feet.x, aim.point.z - aim.feet.z).length() < 0.8 and aim.way.y < -0.6
	var at := aim.feet
	var normal := Vector3.UP
	found.label = "Build it here" if orders.up > 1 else "Put it here"
	if under:
		found.label = "Raise it under you" if orders.up > 1 else "Put it under you"
	elif not orders.stays:
		at = _clear(aim.feet + Vector3.UP * HAND, aim.feet + Vector3.UP * HAND + ahead * maxf(AHEAD, radius + 0.55), radius)
		normal = Vector3.ZERO
		found.label = "Raise it here"
	else:
		var chest := aim.feet + Vector3.UP * HAND
		at = chest + (aim.point - chest).limit_length(REACH)
		normal = aim.hit.normal if aim.hit and at.distance_to(aim.point) < 0.05 else Vector3.ZERO
		if is_wall:
			var gap := market.aimed_gap(aim, REACH)
			if gap:
				if set_out.fit.x * radius * 1.9 > gap.wide - 0.5:
					found.label = "Shut this gap"
				at = gap.at
				normal = Vector3.UP
				turn = gap.turn
	var group := Group.new()
	group.how = "stand"
	group.orders = orders
	group.radius = radius
	group.turn = turn
	if orders.up > 1 and normal.y < 0.5:
		# It has to come out of the ground, wherever that is below here.
		at += normal * radius
		var ground := Matter.current.ray(at, at + Vector3.DOWN * 30.0, SOLID)
		at = ground.position if ground else Vector3(at.x, aim.feet.y, at.z)
		normal = Vector3.UP
	group.on_ground = normal.y >= 0.5
	if group.on_ground and not under:
		at = _off_the_feet(at, aim.feet, radius)
	elif not group.on_ground:
		at += normal * radius * 0.9
	_fill(group, set_out.fit, at, 1.8 if under else 0.0)
	return group


## Puts the balls of a wall in their places. They keep to the room there is: between two
## walls they share it out, and beside one they move over.
func _fill(group: Group, fit: Vector3i, at: Vector3, headroom: float) -> void:
	var apart := group.radius * 1.9
	var many := fit
	var cell := Vector3(apart, apart, group.radius * 1.9)
	var side := group.turn.x
	if fit.x > 1:
		var wide := fit.x * apart
		var low := at + Vector3.UP * (minf(0.6, fit.y * apart * 0.5) if group.on_ground else 0.0)
		var left := _free(low, -side, wide)
		var right := _free(low, side, wide)
		if left + right < wide:
			many.x = maxi(ceili((left + right) / apart - 0.25), 1)
			cell.x = (left + right) / many.x
			at += side * (right - left) / 2.0
		elif left < wide / 2.0:
			at += side * (wide / 2.0 - left)
		elif right < wide / 2.0:
			at -= side * (wide / 2.0 - right)
	if fit.y > 1:
		var high := _free(at + Vector3.UP * 0.1, Vector3.UP, fit.y * apart + headroom) + 0.1 - headroom
		if high < fit.y * apart:
			many.y = maxi(floori(high / apart + 0.3), 1)
			cell.y = minf(high / many.y, apart)
	group.cell = cell
	for z in many.z:
		for x in many.x:
			var foot := at + group.turn * Vector3((x - (many.x - 1) / 2.0) * cell.x, 0, -z * apart)
			if group.on_ground:
				foot.y = _ground(foot, at.y)
			for y in many.y:
				group.spots.append(foot + Vector3.UP * (cell.y * (y + 0.5) if group.on_ground else apart * y))
				group.rows.append(y)


func _group(set_out: Dictionary, orders: PagePlan.Orders, at: Vector3, turn: Basis) -> Group:
	var group := Group.new()
	group.orders = orders
	group.radius = set_out.radius
	group.turn = turn
	var fit: Vector3i = set_out.fit
	for n in (set_out.spots as Array[Vector3]).size():
		var spot: Vector3 = set_out.spots[n]
		group.spots.append(at + turn * Vector3(spot.x, spot.y, -spot.z))
		@warning_ignore("integer_division")
		group.rows.append(n / fit.x % fit.y)
	return group


## How to throw something at this speed so that it comes down there.
static func _throw(from: Vector3, to: Vector3, speed: float, falls: float) -> Vector3:
	var way := to - from
	var weight := WEIGHT * falls
	var level := Vector3(way.x, 0, way.z)
	var far := level.length()
	if weight < WEIGHT * FLOATS or far < 0.1:
		return way.normalized() * speed
	var root := speed ** 4 - weight * (weight * far * far + 2.0 * way.y * speed * speed)
	var rise := atan2(speed * speed - sqrt(root), weight * far) if root >= 0.0 else maxf(PI / 4.0, atan2(way.y, far))
	return (level / far * cos(rise) + Vector3.UP * sin(rise)) * speed


## The way there, stopped short of the first wall.
static func _clear(from: Vector3, to: Vector3, radius: float) -> Vector3:
	var way := to - from
	var hit := Matter.current.ray(from, to + way.normalized() * radius, SOLID)
	return hit.position - way.normalized() * minf(radius * 1.05, from.distance_to(hit.position)) if hit else to


## How many metres there are to the first wall this way, up to `most`.
static func _free(from: Vector3, way: Vector3, most: float) -> float:
	var hit := Matter.current.ray(from, from + way * most, SOLID)
	return from.distance_to(hit.position) if hit else most


## How high the ground is here. Over an edge it stays level.
static func _ground(at: Vector3, level: float) -> float:
	var hit := Matter.current.ray(Vector3(at.x, level + 0.9, at.z), Vector3(at.x, level - 1.2, at.z), SOLID)
	return hit.position.y if hit else level


## Keeps something solid off the detective's toes.
static func _off_the_feet(at: Vector3, feet: Vector3, radius: float) -> Vector3:
	var out := Vector3(at.x - feet.x, 0, at.z - feet.z)
	var least := radius + 0.4
	return at if out.length() >= least or out.length() < 0.01 else at + out.normalized() * (least - out.length())


# --- Making it -------------------------------------------------------------------------

## Casts it. `hand` is where the balls come from.
func begin(target: Dictionary, hand: Vector3) -> void:
	for group: Group in target.groups:
		make(group, hand)


func make(group: Group, hand := Vector3.INF) -> void:
	var balls: Array[SpellBall] = []
	for n in group.spots.size():
		var ball := SpellBall.new(self, group)
		ball.place = group.spots[n]
		ball.start = group.spots[n]
		ball.wait = group.after
		match group.how:
			"stand":
				# From the ground up.
				ball.wait += group.rows[n] * 0.06
			"float", "drop":
				ball.start = hand.lerp(group.spots[n], 0.12) if hand != Vector3.INF else group.spots[n]
		balls.append(ball)
	if group.how == "stand" and plan.ball.is_solid():
		world.add_child(SpellWall.new(self, group, balls))
	else:
		for ball in balls:
			world.add_child(ball)
	if group.how in ["stand", "float"]:
		for ball in balls:
			keep(ball)


## This one stays for as long as the spell does.
func keep(ball: SpellBall) -> void:
	if not is_instance_valid(clock):
		var orders := ball.group.orders
		clock = LastingSpell.new()
		clock.ball = plan.ball
		clock.lasts = plan.ball.lives(orders.stays, orders.linger)
		clock.ended.connect(_over)
		world.add_child(clock)
	clock.join(ball)
	_kept.append(ball)


## Its time is up, or somebody ended it.
func _over() -> void:
	for ball: Variant in _kept:
		if not is_instance_valid(ball) or ball.is_queued_for_deletion():
			continue
		if is_instance_valid(ball.wall):
			ball.wall.leave()
		else:
			ball.end(0.5)
	_kept.clear()


## A ball has come down on something, or run into it.
func land(ball: SpellBall, hit: Dictionary) -> void:
	world.add_child(SpellLook.burst(ball.ball, ball.radius, hit.position, hit.normal))
	Matter.current.stir(hit.position, ball.radius + 0.5)
	ball.end()
