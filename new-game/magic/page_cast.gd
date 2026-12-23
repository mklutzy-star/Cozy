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
## Metres a second for a push, for each further one the same way, for one that has swung
## round first, and for an arrow.
const THROWN := 12.0
const HARDER := 5.0
const SWUNG := 5.0
const ARROW := 30.0
## Seconds between two arrows the same way.
const APART := 0.12
## Metres that a zap goes, and each further one the same way.
const ZAP := 14.0
const FURTHER := 8.0
const WEIGHT := 9.8
## A ball that falls less than this floats.
const FLOATS := 0.12
## What it circles is this far below the circle.
const WAIST := 1.0
## A door that meets nothing opens this many metres past where it was sent, so that it gets
## through a keyhole and into the room.
const PAST := 3.0
## Seconds before what is outside the ring happens to something that never lands.
const MOMENT := 1.0
## In how many places one casting sows seeds at most.
const SOWN := 3
const SOLID := Matter.GROUND | Matter.BIG

var plan: PagePlan
var player: Player
## What the balls are put into.
var world: Node3D
var market: Market
## Runs while something of it stands or floats.
var clock: LastingSpell
## The words on the screen.
var hud: Hud
## With space in it and several ways to go: the holes that lead to each other.
var doors: Array[SpellDoor] = []
## What stands or floats.
var _kept: Array[SpellBall] = []
## Runs while something lies where it was, such as frost.
var _after: LastingSpell
## Where it has touched the ground so far, for what it does there only once.
var _been: Array[Vector3] = []
var _sown: Array[Vector3] = []


## Balls that are made together and do the same.
class Group:
	var orders: PagePlan.Orders
	var radius := Ball.RADIUS
	## How it begins: "stand", "float", "drop", "hand", "circle" or "go".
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
	## Out of what it stands on or against, or zero.
	var normal := Vector3.ZERO
	## It comes up out of the ground.
	var rises := false
	## Where it is sent, and where it goes from there after a zap.
	var goal := Vector3.ZERO
	var beyond := Vector3.ZERO
	## Metres that it can jump there. 0 if it doesn't zap.
	var zaps := 0.0
	## How fast it flies there. 0 if it isn't thrown.
	var speed := 0.0
	var is_arrow := false
	## Seconds before it sets out.
	var after := 0.0
	## It stops in the air after this many metres.
	var stops_at := INF
	## What it circles, or the place where nothing is, and the seconds for each one's turn.
	var circles: Node3D
	var centre := Vector3.ZERO
	var turns: Array[float] = []
	## How far they have hurried ahead on their circles, in radians, and up or down.
	var swung := 0.0
	var raised := 0.0
	## The way each of its beams points, in the world. In the hand they follow the aim.
	var beams: Array[Vector3] = []
	## With Homing, what the ball in the middle goes for first. The others find their own.
	var scent: Scent
	## It carries somebody or gives them air, so it lasts as long as what is put in its place.
	var is_leaned_on := false
	## True for what happens outside the ring of the page, once the first ones have landed.
	var landed := false
	## Which of the ways round the page this one goes, and which of the balls that all do the
	## same it comes from.
	var number := 0
	var lane := 0
	var balls: Array[SpellBall] = []

	## The bodies of the fields that its balls have.
	func fields() -> Array[RID]:
		var those: Array[RID] = []
		for ball: Variant in balls:
			if is_instance_valid(ball) and is_instance_valid(ball.field):
				those.append(ball.field.get_rid())
		return those

	## The one in the middle, which does what they all do together.
	func first() -> int:
		return floori(spots.size() / 2.0)

	func middle() -> Vector3:
		var sum := Vector3.ZERO
		for spot in spots:
			sum += spot
		return sum / spots.size()

	## Whether one of a wall has no other beside it: to its left for -1, to its right for 1.
	func is_last(which: int, way: float) -> bool:
		var side := turn.x * way
		var out := spots[which].dot(side) + cell.x * 0.5
		for spot in spots:
			if spot.dot(side) > out:
				return false
		return true


func _init(of: PagePlan, by: Player, home: Node3D, its_market: Market, screen: Hud) -> void:
	plan = of
	player = by
	world = home
	market = its_market
	hud = screen


# --- Where everything goes --------------------------------------------------------------

## Everything that this page would do for this aim: {at, groups, label, things}.
func look(aim: Aim) -> Dictionary:
	_up_to_the_water(aim)
	var orders := plan.first
	var turn := Basis(Vector3.UP, atan2(-aim.way.x, -aim.way.z))
	var hand := aim.feet + Vector3.UP * HAND
	var found := {things = [] as Array[Thing], at = aim.point, groups = [] as Array[Group], label = ""}
	var scent: Scent = null
	if orders.homing and not orders.stays and (orders.goes() or orders.orbits.is_empty() and orders.lasers.is_empty()):
		scent = Scent.aimed(aim, plan.ball, player)
	if scent:
		_send_after(scent, orders, found, hand, turn, aim.feet)
	elif orders.goes():
		var far := 25.0 if orders.bolts or orders.zaps else 14.0
		var struck := aim.pick(far, func(thing: Thing) -> bool: return not thing.id in Aim.TOO_SMALL)
		var into := aim.ball(far)
		if into and (struck == null or aim.eye.distance_to(into.global_position) < aim.eye.distance_to(struck.middle())):
			struck = null
			found.at = into.global_position
		elif struck:
			found.things.append(struck)
			found.at = struck.middle()
		elif aim.hit.is_empty():
			# Into the air: with Stasis it stops where it can still be seen.
			found.at = hand + aim.way * (REACH * 1.5)
		found.groups = _sent(orders, plan.first.size, hand, turn, found.at, FROM)
		if orders.orbits:
			_swing_first(found.groups, orders, plan.first.size, player, Vector3.ZERO, turn)
		var it := "it" if found.groups.size() == 1 else "them"
		var there := "at the %s" % (struck.facts.name as String).to_lower() if struck else _told(into.ball) if into else "here"
		found.label = "%s %s %s" % ["Shoot" if orders.bolts else "Send" if orders.zaps else "Throw", it, there]
	elif orders.orbits:
		if orders.stays:
			var group := _placed(orders, plan.first.size, aim, turn, found)
			found.at = group.middle() if group.on_ground else group.middle() - Vector3.UP * WAIST
			found.label = "Let it circle here"
			found.groups = _circling(orders, plan.first.size, null, found.at, turn)
		else:
			found.at = aim.feet + turn * Vector3.FORWARD
			found.label = "Let it circle you"
			found.groups = _circling(orders, plan.first.size, player, Vector3.ZERO, turn)
	elif orders.stays or orders.up > 1:
		found.groups.append(_placed(orders, plan.first.size, aim, turn, found))
		found.at = found.groups[0].middle()
	elif orders.lasers and not plan.ball.is_solid():
		var group := _group(plan.places(orders, plan.first.size), orders, hand + turn * Vector3.FORWARD * FROM, turn)
		group.how = "hand"
		found.groups.append(group)
		found.label = "Shine it here" if plan.ball.has("light") else "Point it here"
	elif orders.lasers:
		found.groups.append(_bridgehead(orders, plan.first.size, aim, turn))
		found.label = "Bridge it to here"
	else:
		var group := _let_go(orders, plan.first.size, aim.feet, turn)
		found.groups.append(group)
		found.at = group.middle()
		found.label = "Let it look for %s" % plan.sought() if orders.homing else "Drop it here" if group.how == "drop" else "Float on it" if group.how == "stand" else "Put it round you" if group.how == "round" else "Let it float here"
	for n: int in found.groups.size():
		found.groups[n].number = n
		_point_beams(found.groups[n], hand, found.at if orders.goes() else aim.point)
	return found


## An earlier spell that something is thrown at.
static func _told(what: Ball) -> String:
	if what.has("space"):
		return "into the door" if what.apart else "at the force field"
	return "into the %s" % (BookPages.name_of(what).to_lower() if what.kinds() < 5 else "ball")


## With Homing: to what is aimed at, or else to the nearest thing that it wants.
func _send_after(scent: Scent, orders: PagePlan.Orders, found: Dictionary, hand: Vector3, turn: Basis, feet: Vector3) -> void:
	if scent.thing:
		found.things.append(scent.thing)
	if orders.goes():
		found.at = scent.at()
		found.groups = _sent(orders, orders.size, hand, turn, found.at, FROM)
		if orders.orbits:
			_swing_first(found.groups, orders, orders.size, player, Vector3.ZERO, turn)
	else:
		found.groups.append(_let_go(orders, orders.size, feet, turn))
		found.at = found.groups[0].middle()
	for group: Group in found.groups:
		group.scent = scent
	found.label = "Send %s after %s" % ["it" if found.groups.size() == 1 and found.groups[0].spots.size() == 1 else "them", scent.words()]


## Whatever has to go: one group for each way it goes, and one for each arrow. `off` is
## how far from `from` they begin.
func _sent(orders: PagePlan.Orders, size: int, from: Vector3, turn: Basis, goal: Vector3, off: float) -> Array[Group]:
	var all: Array[Group] = []
	var set_out := plan.places(_not_round(orders), size, PagePlan.groups(orders))
	var fit: Vector3i = set_out.fit
	var radius: float = set_out.radius
	var tall := (fit.y - 1) * radius * 1.9
	# So that it touches the ground at the place itself, and not on the way there.
	var ground := Matter.current.ray(goal + Vector3.UP * 0.05, goal + Vector3.DOWN * (radius + tall / 2.0), SOLID)
	if ground:
		goal.y = ground.position.y + radius * SpellBall.FEELS + tall / 2.0
	var zaps := orders.zaps.keys()
	var shots: Array[Vector2i] = []
	for way in orders.shots():
		for n in orders.shots()[way]:
			shots.append(Vector2i(way, n))
	for n in maxi(zaps.size(), shots.size()):
		var way: int = zaps[n % zaps.size()] if zaps else shots[n].x
		var out := turn * Basis(Vector3.UP, -PagePlan.angle(way))
		var there := from + Basis(Vector3.UP, -PagePlan.angle(way)) * (goal - from)
		var start := _clear(from, from + out * Vector3.FORWARD * (off + maxf(radius - Ball.RADIUS, 0.0)), radius)
		if tall > 0.0 or radius > HAND:
			# A wall of them starts just above the ground.
			start.y = maxf(start.y - tall / 2.0, _ground(start, from.y - HAND) + radius * 1.1)
		var group := _group(set_out, orders, start, out)
		group.how = "go"
		group.goal = there
		if zaps:
			group.zaps = ZAP + FURTHER * (orders.zaps[way] - 1)
		if shots:
			var shot := shots[n % shots.size()]
			group.is_arrow = orders.bolts.has(shot.x)
			group.speed = (ARROW if group.is_arrow else THROWN) + HARDER * (orders.pushes.get(shot.x, 0) - (0 if group.is_arrow else 1))
			group.after = shot.y * APART
			group.beyond = there if shot.x == way else from + turn * Basis(Vector3.UP, -PagePlan.angle(shot.x)) * Vector3.FORWARD * REACH
			var far := group.middle().distance_to(group.beyond)
			if orders.stays and (group.is_arrow or plan.ball.falls() < FLOATS):
				group.stops_at = maxf(far, 1.0)
			elif plan.ball.can("door") and (group.is_arrow or plan.ball.falls() < FLOATS):
				group.stops_at = far + PAST
		all.append(group)
	return all


## The same orders without Orbit, for the shape that a group has.
static func _not_round(orders: PagePlan.Orders) -> PagePlan.Orders:
	if orders.orbits.is_empty():
		return orders
	var those := PagePlan.Orders.new()
	those.size = orders.size
	those.up = orders.up
	return those


## With Orbit they swing round once before they go. Every one that goes gets a set of all
## that is on the circles.
func _swing_first(groups: Array[Group], orders: PagePlan.Orders, size: int, what: Node3D, place: Vector3, turn: Basis) -> void:
	var round_it := _circling(orders, size, what, place, turn, groups.size())[0]
	for group in groups:
		group.how = "circle"
		group.radius = round_it.radius
		group.spots = round_it.spots.duplicate()
		group.rows = round_it.rows
		group.turns = round_it.turns
		group.circles = round_it.circles
		group.centre = round_it.centre
		group.turn = turn
		if group.speed > 0.0:
			group.speed += SWUNG


func _circling(orders: PagePlan.Orders, size: int, what: Node3D, place: Vector3, turn: Basis, sets := 1) -> Array[Group]:
	var set_out := plan.places(orders, size, sets * orders.circles())
	var middle := (what.global_position if what else place) + Vector3.UP * WAIST
	var group := _group(set_out, orders, middle, turn)
	group.how = "circle"
	group.turns = set_out.turns
	group.circles = what
	group.centre = place
	return [group]


## What only leaves the hand. It drops in front of the detective, or floats there.
func _let_go(orders: PagePlan.Orders, size: int, feet: Vector3, turn: Basis) -> Group:
	var set_out := plan.places(orders, size)
	var radius: float = set_out.radius
	if plan.ball.can("floating_rock") and not orders.homing:
		# It comes up under their feet and carries them.
		var rock := _stood(orders, set_out, feet, Vector3.UP, turn, true)
		rock.is_leaned_on = true
		return rock
	var hand := feet + Vector3.UP * HAND
	var middle := feet + Vector3.UP * maxf(HAND, radius + 0.15) + turn * Vector3.FORWARD * maxf(AHEAD, radius + 0.55)
	var group := _group(set_out, orders, middle, turn)
	group.how = "float" if plan.ball.falls() < FLOATS or orders.homing else "drop"
	if plan.ball.can("air") and radius >= SpellField.ROOM and group.spots.size() == 1 and not orders.homing:
		# Air that goes with them.
		group.how = "round"
		group.is_leaned_on = true
		group.spots[0] = feet + Vector3.UP * Bubble.MIDDLE
		return group
	for n in group.spots.size():
		group.spots[n] = _clear(hand, group.spots[n], radius)
		if plan.ball.can("field") and radius >= SpellField.ROOM:
			# A dome on the ground, to walk into.
			group.spots[n].y = _ground(group.spots[n], feet.y) + SpellField.middle_above(radius)
	return group


## Where a bridge begins: a ball at the detective's feet, half in the ground.
func _bridgehead(orders: PagePlan.Orders, size: int, aim: Aim, turn: Basis) -> Group:
	var set_out := plan.places(orders, size)
	var at := aim.feet + turn * Vector3.FORWARD * (0.55 + (set_out.radius as float) * 0.5)
	at.y = _ground(at, aim.feet.y) - (set_out.radius as float) * 0.75
	var group := _group(set_out, orders, at, turn)
	group.how = "stand"
	group.is_leaned_on = true
	group.cell = Vector3.ONE * group.radius * 1.9
	return group


## What stands where it is put, or rises out of the ground.
func _placed(orders: PagePlan.Orders, size: int, aim: Aim, turn: Basis, found: Dictionary) -> Group:
	var set_out := plan.places(_not_round(orders), size)
	var radius: float = set_out.radius
	var is_wall := orders.up > 1 and orders.across > 1
	var under := Vector2(aim.point.x - aim.feet.x, aim.point.z - aim.feet.z).length() < 0.8 and aim.way.y < -0.6
	var chest := aim.feet + Vector3.UP * HAND
	var at := aim.feet
	var normal := Vector3.UP
	found.label = "Build it here" if orders.up > 1 else "Put it here"
	if under:
		found.label = "Raise it under you" if orders.up > 1 else "Put it under you"
	elif not orders.stays:
		at = _clear(chest, chest + turn * Vector3.FORWARD * maxf(AHEAD, radius + 0.55), radius)
		normal = Vector3.ZERO
		found.label = "Raise it here"
	else:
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
	return _stood(orders, set_out, at, normal, turn, under)


## A group that stands at a place on something, or in the air when `normal` is zero.
func _stood(orders: PagePlan.Orders, set_out: Dictionary, at: Vector3, normal: Vector3, turn: Basis, under := false) -> Group:
	var group := Group.new()
	group.how = "stand"
	group.orders = orders
	group.radius = set_out.radius
	group.turn = turn
	if orders.up > 1 and normal.y < 0.5:
		# It has to come out of the ground, wherever that is below here.
		at += normal * group.radius
		var ground := Matter.current.ray(at, at + Vector3.DOWN * 30.0, SOLID)
		at = ground.position if ground else Vector3(at.x, player.global_position.y, at.z)
		at.y = maxf(at.y, Matter.current.water_top(at))
		normal = Vector3.UP
	group.on_ground = normal.y >= 0.5
	group.normal = normal
	group.rises = group.on_ground and plan.ball.is_rock()
	if group.on_ground and not under and not plan.ball.can("field"):
		at = _off_the_feet(at, player.global_position, group.radius)
	elif not group.on_ground:
		at += normal * group.radius * 0.9
		if plan.ball.can("door") and group.radius >= SpellDoor.ROOM:
			# It comes down to where somebody can walk into it.
			var ground := Matter.current.ray(at, at + Vector3.DOWN * (SpellDoor.DROP + group.radius), SOLID)
			if ground:
				at.y = ground.position.y
				group.on_ground = true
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
			var low := SpellField.middle_above(group.radius) if plan.ball.has("space") and many.y == 1 else cell.y * 0.5
			for y in many.y:
				group.spots.append(foot + Vector3.UP * (low + cell.y * y if group.on_ground else apart * y))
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


## Where the beams of a group point: at what is aimed at, or level from what stands.
func _point_beams(group: Group, from: Vector3, at: Vector3) -> void:
	group.beams.clear()
	var ahead := group.turn * Vector3.FORWARD
	if group.how in ["hand", "stand", "go"] and not group.orders.stays and not group.landed:
		ahead = group.middle().direction_to(at) if group.how == "hand" else (at - from + Vector3.UP * (HAND if group.how == "stand" else 0.0)).normalized()
	for way in group.orders.lasers:
		group.beams.append(Basis(Vector3.UP, -PagePlan.angle(way)) * ahead)


## Nothing in the sea stops a ray, so this brings what is aimed at up from its bed.
static func _up_to_the_water(aim: Aim) -> void:
	var level := Matter.current.water_top(aim.point)
	if level < aim.point.y or aim.eye.y < level or aim.way.y > -0.001:
		return
	var at := aim.eye + aim.way * ((level - aim.eye.y) / aim.way.y)
	if Matter.current.water_top(at) == level:
		aim.point = at
		aim.hit = {position = at, normal = Vector3.UP, collider = null, open_water = true}


## How to throw something at this speed so that it comes down there.
static func aimed(from: Vector3, to: Vector3, speed: float, falls: float) -> Vector3:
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
	for n in group.spots.size():
		var ball := SpellBall.new(self, group, n)
		ball.place = group.spots[n]
		ball.start = group.spots[n]
		ball.wait = group.after
		match group.how:
			"stand":
				# From the ground up.
				ball.wait += group.rows[n] * 0.06
			"float", "drop":
				ball.start = hand.lerp(group.spots[n], 0.12) if hand != Vector3.INF else group.spots[n]
		group.balls.append(ball)
	var field: SpellField = null
	if plan.ball.can("field") and group.how in ["stand", "float"] and group.balls.size() > 1 and not group.orders.homing:
		# One skin round all of them.
		field = SpellField.new(group.balls.duplicate())
		for ball in group.balls:
			ball.field = field
	if group.how == "stand" and plan.ball.is_rock():
		var wall := SpellWall.new(self, group)
		world.add_child(wall)
		if field:
			wall.add_child(field)
	else:
		if field:
			world.add_child(field)
		for ball in group.balls:
			world.add_child(ball)
	if group.how in ["stand", "float", "hand", "circle", "round"]:
		for ball in group.balls:
			keep(ball)
	var leader := group.balls[group.first()]
	if group.orders.pull:
		leader.add_child(SpellPull.new(leader))
	for way in group.beams.size():
		leader.add_child(SpellLaser.new(leader, way))


## This one stays for as long as the spell does.
func keep(ball: SpellBall) -> void:
	if _kept.has(ball):
		return
	if not is_instance_valid(clock):
		var orders := ball.group.orders
		clock = LastingSpell.new()
		clock.ball = plan.ball
		clock.lasts = plan.ball.lives(orders.stays or ball.group.is_leaned_on, orders.linger)
		clock.ended.connect(_over)
		world.add_child(clock)
	elif plan.ball.can("door"):
		# Its time starts again once there is somewhere to go.
		clock.at_least(plan.ball.lives(ball.group.orders.stays, ball.group.orders.linger))
	clock.join(ball)
	_kept.append(ball)
	if ball.ball.can("door"):
		var those: Array[SpellBall] = [ball]
		if ball.group.how == "stand":
			# Those of a wall make one hole together.
			those = ball.group.balls.duplicate()
		if ball == those[0]:
			world.add_child(SpellDoor.new(those))


## The clock of what it leaves lying about. It runs for at least this long.
func after(seconds: float) -> LastingSpell:
	if not is_instance_valid(_after):
		_after = LastingSpell.new()
		_after.ball = plan.ball
		_after.lasts = 0.0
		world.add_child(_after)
	_after.at_least(seconds)
	return _after


## True the first time that something of this casting touches the ground round here.
func is_new_here(at: Vector3, apart: float) -> bool:
	if _been.any(func(other: Vector3) -> bool: return other.distance_to(at) < apart):
		return false
	_been.append(at)
	return true


## The balls of a wall don't all sow, or there would be more plants than can grow here.
func may_sow(at: Vector3) -> bool:
	if _sown.size() >= SOWN or _sown.any(func(other: Vector3) -> bool: return other.distance_to(at) < 2.0):
		return false
	_sown.append(at)
	return true


func say(title: String, more := "") -> void:
	if hud:
		hud.say(title, more)


## Somebody has had enough of it.
func stop() -> void:
	if is_instance_valid(clock):
		clock.stop()


## Its time is up, or somebody ended it.
func _over() -> void:
	for ball: Variant in _kept:
		if not is_instance_valid(ball) or ball.is_queued_for_deletion():
			continue
		if is_instance_valid(ball.wall):
			ball.leave_beams()
			ball.wall.leave()
		else:
			ball.end(0.5)
	_kept.clear()


# --- Once it has landed ---------------------------------------------------------------------

## A ball has come down on something, or run into it: {position, normal, collider}. What
## is outside the ring of the page happens now.
func land(ball: SpellBall, hit: Dictionary) -> void:
	if ball.group.landed or plan.later.is_empty():
		if ball.group.is_arrow:
			_let_go_inside(ball, hit)
			ball.stay(hit)
		elif ball.group.orders.stays or ball.ball.can("door"):
			# A door opens where it lands.
			ball.stay(hit)
		else:
			burst(ball, hit)
	else:
		_go_on(ball, hit)


## With more than one Homing it gives everything to this one, and goes on to the next.
func pass_on(ball: SpellBall, hit: Dictionary) -> void:
	world.add_child(SpellLook.burst(ball.ball, ball.radius * 0.7, hit.position, hit.normal))
	_give(ball, Touch.of(ball, hit))


## What is in it comes out, through its field if it has one.
func _give(ball: SpellBall, touch: Touch, reach := 0.0) -> void:
	if is_instance_valid(ball.field):
		ball.field.is_open = true
	if reach > 0.0:
		touch.spread(reach)
	else:
		touch.go()
	if is_instance_valid(ball.field):
		ball.field.is_open = false


## What balls of this casting are after already.
func claimed() -> Array[Scent]:
	var after_those: Array[Scent] = []
	for ball in SpellBall.all:
		if ball.cast == self and ball.nose and ball.nose.wants:
			after_those.append(ball.nose.wants)
	return after_those


## It breaks, and gives what is in it.
func burst(ball: SpellBall, hit: Dictionary) -> void:
	world.add_child(SpellLook.burst(ball.ball, ball.radius, hit.position, hit.normal))
	Matter.current.stir(hit.position, ball.radius + 0.5)
	_give(ball, Touch.of(ball, hit))
	ball.end()


## An arrow gives everything to what it goes into, three times as strong.
func _let_go_inside(ball: SpellBall, hit: Dictionary) -> void:
	world.add_child(SpellLook.burst(ball.ball, ball.radius * 0.6, hit.position, hit.normal))
	var touch := Touch.of(ball, hit)
	if hit.collider is Thing:
		touch.only = hit.collider
		touch.power *= 3.0
	touch.go()


func _go_on(ball: SpellBall, hit: Dictionary) -> void:
	var orders := plan.later
	var size := plan.size_after()
	var way := Vector3(ball.velocity.x, 0, ball.velocity.z)
	if way.length() < 0.5:
		way = ball.group.turn * Vector3.FORWARD
	if absf(hit.normal.y) < 0.5 and way.dot(hit.normal) < 0.0:
		way = way.bounce(hit.normal)
	var turn := Basis(Vector3.UP, atan2(-way.x, -way.z))
	var here: Vector3 = hit.position + hit.normal * ball.radius
	var made: Array[Group] = []
	if orders.goes():
		# It hops on, and what weighs nothing glides.
		var hop := 0.45 if plan.ball.falls() >= FLOATS else 0.08
		made = _sent(orders, size, here, turn, here + (turn * Vector3.FORWARD + Vector3.UP * hop) * REACH, ball.radius + 0.1)
		if orders.orbits:
			_swing_first(made, orders, size, hit.collider as Thing, hit.position, turn)
	elif orders.orbits:
		made = _circling(orders, size, hit.collider as Thing, hit.position, turn)
	elif orders.homing and not orders.stays:
		# From here it follows its nose.
		var group := _group(plan.places(orders, size), orders, here + hit.normal * 0.3, turn)
		group.how = "float"
		made.append(group)
	else:
		made.append(_stood(orders, plan.places(orders, size), hit.position, hit.normal, turn))
	var most := maxi(floori(float(PagePlan.MOST_BALLS) / maxi(ball.group.balls.size() * PagePlan.groups(plan.first) * made.size(), 1)), 1)
	for k in made.size():
		var group := made[k]
		group.landed = true
		group.number = ball.group.number * made.size() + k
		group.lane = ball.lane()
		group.rises = group.rises and orders.up > 1
		_thin_out(group, most)
		_point_beams(group, here, here)
		if group.how == "stand" and _breaks(orders) and not plan.ball.can("door"):
			for n in group.spots.size():
				var spot := group.spots[n]
				world.add_child(SpellLook.burst(ball.ball, group.radius, spot, hit.normal))
				var there := hit.duplicate()
				there.position = spot - hit.normal * (group.cell.y * 0.5 if group.on_ground else group.radius * 0.9)
				var touch := Touch.of(ball, there)
				touch.power = plan.power(true)
				if orders.area and n == group.first():
					touch.first = true
					touch.wide = edge(group) + PagePlan.reach(orders)
				touch.go()
				if touch.wide > 0.0:
					_run_out(touch, touch.wide)
		else:
			make(group, here)
	ball.end()


## The ring of Area, from the ground under a ball, or under the middle of its circle.
func ring(ball: SpellBall) -> void:
	var ground := _under(ball.centre() if ball.group.how == "circle" and not ball.is_moving() else ball.global_position)
	if ground.is_empty() or ball.ball.can("door") and ball.group.number > 0:
		# Only the first door calls things in. They stay where the others let them out.
		return
	var touch := Touch.of(ball, ground)
	var reach := edge(ball.group) + PagePlan.reach(ball.group.orders)
	touch.first = ball.rang_at.distance_to(ground.position) > reach * 0.7
	if touch.first:
		ball.rang_at = ground.position
	_give(ball, touch, reach)
	_run_out(touch, reach)


func _run_out(touch: Touch, reach: float) -> void:
	var ground := _under(touch.at + touch.normal * 0.15)
	if ground:
		var wave := SpellWave.new(touch, reach)
		wave.position = ground.position
		world.add_child(wave)


## From the middle of a group to its edge.
static func edge(group: Group) -> float:
	var middle := group.middle()
	var far := 0.0
	for spot in group.spots:
		far = maxf(far, Vector2(spot.x - middle.x, spot.z - middle.z).length())
	return far + group.radius


## The ground or the water under a place, or nothing if that is far down.
static func _under(at: Vector3) -> Dictionary:
	var ground := Matter.current.ray(at + Vector3.UP * 0.1, at + Vector3.DOWN * 5.0, SOLID)
	var level := Matter.current.water_top(at)
	if level > at.y - 5.0 and (ground.is_empty() or level > ground.position.y):
		return {position = Vector3(at.x, level, at.z), normal = Vector3.UP, collider = null, open_water = true}
	return ground


## True when nothing outside the ring gives it a reason to stay where it landed.
static func _breaks(orders: PagePlan.Orders) -> bool:
	return not orders.stays and orders.size <= 0 and orders.up == 1 and orders.linger == 0 and orders.pull == 0 and orders.homing == 0 and orders.lasers.is_empty()


## Many that land and each become many would be too many. Those in the middle stay.
static func _thin_out(group: Group, most: int) -> void:
	if group.spots.size() <= most:
		return
	var middle := group.middle()
	var order := range(group.spots.size())
	order.sort_custom(func(a: int, b: int) -> bool: return group.spots[a].distance_to(middle) < group.spots[b].distance_to(middle))
	var spots: Array[Vector3] = []
	var rows: Array[int] = []
	var turns: Array[float] = []
	for n: int in order.slice(0, most):
		spots.append(group.spots[n])
		rows.append(group.rows[n])
		if group.turns:
			turns.append(group.turns[n])
	group.spots = spots
	group.rows = rows
	group.turns = turns


## A moment after it was made, for what never lands: what is outside the ring.
func go_on_from(group: Group) -> void:
	var those: Array[SpellBall] = []
	for ball: Variant in group.balls:
		if is_instance_valid(ball) and ball.is_there():
			those.append(ball)
	if those.is_empty():
		return
	var orders := plan.later
	if orders.goes() or orders.orbits or orders.homing and not orders.stays:
		for ball in those:
			_go_on(ball, {position = ball.global_position, normal = Vector3.ZERO, collider = null})
	elif orders.balls() == 1 and (orders.size == 0 or those.size() == 1 or group.how == "circle"):
		_change(group, those)
	else:
		# They are one thing, so they grow as one.
		var low := those[0].global_position
		for ball in those:
			low = low if low.y < ball.global_position.y else ball.global_position
			if ball.wall:
				# It makes room for the new one.
				ball.wall.collision_layer = 0
		var foot := group.middle()
		foot.y = low.y - (group.cell.y / 2.0 if group.on_ground else 0.0)
		var both := _both(group.orders, orders)
		var bigger := _stood(both, plan.places(both, plan.size_after()), foot, Vector3.UP if group.on_ground else Vector3.ZERO, group.turn)
		bigger.landed = true
		bigger.rises = bigger.rises and orders.up > 1
		_point_beams(bigger, foot, foot)
		for ball in those:
			ball.end()
		make(bigger, foot)


## It goes on as it is, only bigger, longer or with more to it.
func _change(group: Group, those: Array[SpellBall]) -> void:
	var orders := plan.later
	group.landed = true
	for ball in those:
		ball.power = plan.power(true)
		ball.size = plan.size_after()
		if orders.size != 0:
			ball.grow_to(ball.ball.radius(plan.size_after()))
	if is_instance_valid(clock) and (orders.linger or orders.stays):
		clock.lasts = plan.ball.lives(orders.stays or group.orders.stays or group.is_leaned_on, orders.linger + group.orders.linger)
	if orders.pull:
		those[0].add_child(SpellPull.new(those[0], orders.pull))
	if orders.lasers or orders.area or orders.homing:
		group.orders = _both(group.orders, orders)
	if orders.lasers:
		_point_beams(group, those[0].global_position, those[0].global_position)
		for way in group.beams.size():
			those[0].add_child(SpellLaser.new(those[0], way))


## Two sets of orders as one, for something that stays where it is.
static func _both(a: PagePlan.Orders, b: PagePlan.Orders) -> PagePlan.Orders:
	var both := PagePlan.Orders.new()
	both.size = a.size + b.size
	both.strong = a.strong + b.strong
	both.linger = a.linger + b.linger
	both.pull = a.pull + b.pull
	both.area = b.area
	both.homing = b.homing
	both.across = a.across + b.across - 1
	both.along = a.along + b.along - 1
	both.up = a.up + b.up - 1
	both.stays = a.stays or b.stays
	both.lasers = a.lasers.duplicate()
	both.lasers.merge(b.lasers)
	return both
