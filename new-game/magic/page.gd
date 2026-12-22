class_name PagePlan
extends RefCounted
## What the symbols on a page tell a spell to do. They don't care what is in it.
##
## Only the place matters, not the order they were put down in. The side of the page
## is the direction, one of eight: the top is ahead of the detective, the bottom is
## back towards them. Inside the ring happens as the spell leaves the hand. Outside the
## ring happens when it lands. The same symbol twice counts twice.

## In the order of the book: how it goes, where it stays, how much.
const SYMBOLS: Array[String] = [
	"push", "zap", "bolt", "laser", "homing",
	"stasis", "orbit", "spread", "raise", "pull",
	"enlarge", "small", "area", "strength", "linger",
]
## Places are measured in rings from the middle, y down. Elements go inside this.
const MIDDLE := 0.5
const RING := 1.0
const EDGE := 1.6
## Most of each that fit.
const MOST_ELEMENTS := 12
const MOST_SYMBOLS := 14
## The most pieces from one page. More than that, and there are fewer, bigger ones.
const MOST_BALLS := 40
const WAYS: Array[String] = ["ahead", "ahead and right", "right", "back and right", "back to you", "back and left", "left", "ahead and left"]
## How far from the middle the first circle of Orbit is, and each one outside it.
const CIRCLE := 1.5
const NEXT_CIRCLE := 0.8
## Seconds for one turn of the first circle. Further out is slower, as planets are.
const TURN := 2.4


## What one band of the page says.
class Orders:
	## Enlarge less small.
	var size := 0
	var strong := 0
	var linger := 0
	var pull := 0
	var area := 0
	## How many things it goes to, one after another.
	var homing := 0
	## Pieces side by side, one behind another, and one on top of another.
	var across := 1
	var along := 1
	var up := 1
	## How many point each way: from 0 for ahead to 7, clockwise. Every way gets a piece
	## of its own, and two that point the same way make it go twice as hard. Two bolts
	## the same way are two arrows, and two orbits are two circles.
	var pushes: Dictionary[int, int] = {}
	var zaps: Dictionary[int, int] = {}
	var bolts: Dictionary[int, int] = {}
	var lasers: Dictionary[int, int] = {}
	var orbits: Dictionary[int, int] = {}
	var stays := false
	var stays_for := 0

	func is_empty() -> bool:
		return size == 0 and strong == 0 and linger == 0 and pull == 0 and area == 0 and homing == 0 and balls() == 1 and not goes() and lasers.is_empty() and orbits.is_empty() and not stays

	func goes() -> bool:
		return pushes.size() + zaps.size() + bolts.size() > 0

	func has(symbol: String) -> bool:
		match symbol:
			"push": return pushes.size() > 0
			"zap": return zaps.size() > 0
			"bolt": return bolts.size() > 0
			"laser": return lasers.size() > 0
			"homing": return homing > 0
			"stasis": return stays
			"orbit": return orbits.size() > 0
			"spread": return across * along > 1
			"raise": return up > 1
			"pull": return pull > 0
			"enlarge": return size > 0
			"small": return size < 0
			"area": return area > 0
			"strength": return strong > 0
			"linger": return linger > 0
		return false

	func balls() -> int:
		return across * along * up

	## The ways it flies, with how many go each way: one for a push, one for each bolt.
	func shots() -> Dictionary[int, int]:
		var all: Dictionary[int, int] = {}
		for way in pushes:
			all[way] = 1
		for way in bolts:
			all[way] = bolts[way]
		all.sort()
		return all

	func circles() -> int:
		var all := 0
		for way in orbits:
			all += orbits[way]
		return all


var ball := Ball.new()
var first := Orders.new()
var later := Orders.new()


## Reads a page: every {id, at} on it, in any order.
static func read(page: Array[Dictionary]) -> PagePlan:
	var plan := PagePlan.new()
	var elements := []
	var near: Array[Dictionary] = []
	var far: Array[Dictionary] = []
	for one in page:
		if Ball.ELEMENTS.has(one.id):
			elements.append(one.id)
		elif one.at.length() < RING:
			near.append(one)
		else:
			far.append(one)
	plan.ball = Ball.of(elements)
	plan.first = _orders(near)
	plan.later = _orders(far)
	plan.ball.apart = groups(plan.first) > 1 or groups(plan.later) > 1
	return plan


static func _orders(symbols: Array[Dictionary]) -> Orders:
	var orders := Orders.new()
	for one in symbols:
		var way := wrapi(roundi(atan2(one.at.x, -one.at.y) / (PI / 4.0)), 0, 8)
		match one.id:
			"push": orders.pushes[way] = orders.pushes.get(way, 0) + 1
			"zap": orders.zaps[way] = orders.zaps.get(way, 0) + 1
			"bolt": orders.bolts[way] = orders.bolts.get(way, 0) + 1
			"laser": orders.lasers[way] = orders.lasers.get(way, 0) + 1
			"orbit": orders.orbits[way] = orders.orbits.get(way, 0) + 1
			"homing": orders.homing += 1
			"pull": orders.pull += 1
			"enlarge": orders.size += 1
			"small": orders.size -= 1
			"area": orders.area += 1
			"strength": orders.strong += 1
			"linger": orders.linger += 1
			"raise": orders.up += 3
			"stasis":
				orders.stays = true
				orders.stays_for += 1
			"spread":
				# To the sides it makes a row, up or down the page a line, and in a
				# corner a square.
				orders.across += [0, 2, 4, 2][way % 4]
				orders.along += [4, 2, 0, 2][way % 4]
	for ways: Dictionary[int, int] in [orders.pushes, orders.zaps, orders.bolts, orders.lasers, orders.orbits]:
		ways.sort()
	return orders


## The direction of a way, in radians clockwise from ahead.
static func angle(way: int) -> float:
	return way * PI / 4.0


## Where the pieces of one group stand: x across, y up, z ahead, in metres. With them
## comes the radius of each, which grows when there would be too many, and `fit`, how
## many there are each way. They are measured from the middle of the lowest row, or with
## Orbit from the middle of the circle, and there `turns` holds the seconds that each
## one takes for a turn.
func places(orders: Orders, size: int, sets := 1) -> Dictionary:
	var wide := ball.radius(size)
	var counts := Vector3i(orders.across, orders.up, orders.along)
	var circles := maxi(orders.circles(), 1)
	@warning_ignore("integer_division")
	var together := maxi(sets / circles, 1)
	var bigger := 1.0
	while _count(counts, bigger) * circles * together > MOST_BALLS and bigger < 12.0:
		bigger += 0.1
	var fit := Vector3i(ceili(counts.x / bigger), ceili(counts.y / bigger), ceili(counts.z / bigger))
	var radius := wide * bigger
	var apart := radius * 1.9
	var spots: Array[Vector3] = []
	var turns: Array[float] = []
	if orders.orbits:
		for way in orders.orbits:
			for circle in orders.orbits[way]:
				for z in fit.z:
					var out := CIRCLE + maxf(radius - 0.3, 0.0) + (circle + z) * maxf(NEXT_CIRCLE, apart)
					for x in fit.x:
						var at := angle(way) + TAU * x / fit.x
						for y in fit.y:
							spots.append(Vector3(sin(at) * out, y * apart, cos(at) * out))
							turns.append(turn(out))
	else:
		for z in fit.z:
			for y in fit.y:
				for x in fit.x:
					spots.append(Vector3((x - (fit.x - 1) / 2.0) * apart, y * apart, z * apart))
	return {radius = radius, spots = spots, turns = turns, fit = fit}


static func _count(counts: Vector3i, bigger: float) -> int:
	return ceili(counts.x / bigger) * ceili(counts.y / bigger) * ceili(counts.z / bigger)


## Seconds for one turn this far from the middle, clockwise seen from above.
static func turn(out: float) -> float:
	return minf(TURN * pow(out / CIRCLE, 1.5), 20.0)


## How far round it everything feels it, from its own edge, in metres. 0 without Area.
static func reach(orders: Orders) -> float:
	return 1.0 + 2.0 * orders.area if orders.area else 0.0


## Its size once it has landed. Enlarge outside the ring makes even a marble big, and
## Small makes even a huge one small.
func size_after() -> int:
	if later.size == 0 or first.size != 0 and signi(first.size) == signi(later.size):
		return first.size + later.size
	return later.size


## How many times as strong it is, as it leaves the hand or once it has landed.
func power(landed := false) -> float:
	return 1.0 + first.strong + (later.strong if landed else 0)


## How many groups it makes in a band: one for each way it goes, and one for each
## arrow and each circle.
static func groups(orders: Orders) -> int:
	var shots := 0
	for many: int in orders.shots().values():
		shots += many
	return maxi(maxi(shots, orders.zaps.size()), 1) * maxi(orders.circles(), 1)


# --- What the page says ------------------------------------------------------------------

## The page in plain words: what it does, and where it goes.
func words() -> String:
	if ball.count() == 0:
		return "Put an element in the middle."
	var parts: Array[String] = [_first_words()]
	if not later.is_empty():
		parts.append(_later_words())
	return " ".join(parts)


## What it does, in at most this many lines: the two rarest things that are in it, what
## the symbols make of it, and then the rest.
func lines(most := 4) -> Array[String]:
	var said: Array[String] = []
	var does := ball.does().filter(func(id: String) -> bool: return not Ball.DOES[id].has("waits"))
	for id: String in does.slice(0, 2):
		said.append(Ball.DOES[id].says)
	for symbol in SYMBOLS:
		if first.has(symbol) or later.has(symbol):
			for id in ball.with(symbol).slice(0, 1):
				said.append(Ball.WITH[symbol][id].says)
	for id: String in does.slice(2):
		said.append(Ball.DOES[id].says)
	return said.slice(0, most)


func _first_words() -> String:
	var does: Array[String] = []
	if first.orbits:
		var round_what := "the place you aim at" if first.stays else "you"
		does.append(("circles %s once" if first.goes() else "circles %s") % round_what)
	if first.zaps:
		does.append("zaps %s" % _where(first.zaps))
	if first.pushes or first.bolts:
		does.append(_flight(first))
	if does.is_empty():
		if first.homing:
			does.append("goes looking for %s" % sought())
		elif first.lasers and not first.stays:
			does.append("stays at your feet" if ball.is_solid() else "stays in your hand")
		elif first.stays:
			does.append("forms where you aim and stays there")
		elif first.up > 1:
			does.append("rises in front of you")
		elif ball.can("floating_rock"):
			does.append("comes up under you and carries you")
		elif ball.can("air") and first.size > 0 and first.balls() == 1:
			does.append("goes with you, all round you")
		else:
			does.append("drops in front of you" if ball.falls() > 0.12 else "floats in front of you")
	elif first.homing:
		does.append("finds its own way to %s" % sought())
	if first.goes() and first.stays:
		does.append("stays where it stops")
	if first.homing > 1:
		does.append("goes on to %d more" % (first.homing - 1))
	var how := _shape(first)
	if first.lasers:
		how.append(("with a solid bar %s" if ball.is_solid() else "with a beam %s") % _where(first.lasers))
	if first.size > 0:
		how.append("big enough to walk into" if first.size == 1 else "huge")
	elif first.size < 0:
		how.append("as small as a marble")
	if first.strong:
		how.append("%s as strong" % _times(first.strong + 1))
	if first.area:
		how.append("felt by everything within %d m" % roundi(reach(first)))
	if first.pull:
		how.append("drawing loose things to it")
	if first.linger:
		how.append("for longer than usual" if first.linger == 1 else "for a very long time")
	var line := "It " + _steps(does)
	if how:
		line += ", " + _list(how)
	return line + "."


func _later_words() -> String:
	var does: Array[String] = []
	if later.size > 0:
		does.append("grows big enough to walk into" if size_after() == 1 else "grows huge")
	elif later.size < 0:
		does.append("shrinks")
	if later.strong:
		does.append("gets %s as strong" % _times(int(power(true))))
	if later.across > 1 or later.along > 1:
		does.append("spreads %s" % ("out all round" if later.across > 1 and later.along > 1 else "sideways" if later.across > 1 else "ahead"))
	if later.up > 1:
		does.append("rises")
	if later.area:
		does.append("reaches everything within %d m" % roundi(reach(later)))
	if later.pull:
		does.append("draws loose things to it")
	if later.orbits:
		does.append("circles the place")
	if later.zaps:
		does.append("zaps %s" % _where(later.zaps))
	if later.pushes or later.bolts:
		does.append(_flight(later, "flies on"))
	if later.homing:
		does.append("goes looking for %s" % sought(true))
	if later.lasers:
		does.append(("grows a solid bar %s" if ball.is_solid() else "sends a beam %s") % _where(later.lasers))
	if later.linger:
		does.append("lasts longer")
	if later.stays:
		does.append("stays")
	return "%s, it %s." % ["When it lands" if first.goes() or not first.stays and not first.lasers and not first.orbits and ball.falls() > 0.12 else "After a moment", _list(does)]


## "flies ahead", "shoots 3 arrows right", or both.
static func _flight(orders: Orders, flies := "flies") -> String:
	var said: Array[String] = []
	var thrown: Dictionary[int, int] = {}
	for way in orders.pushes:
		if not orders.bolts.has(way):
			thrown[way] = 1
	if thrown:
		said.append("%s %s" % [flies, _where(thrown)])
	if orders.bolts:
		var arrows := 0
		for way in orders.bolts:
			arrows += orders.bolts[way]
		said.append("%s %s" % ["shoots like an arrow" if arrows == 1 else "shoots %d arrows" % arrows, _where(orders.bolts)])
	return " and ".join(said)


## What Homing goes for: what is aimed at, or else what is in it looks by itself.
func sought(next := false) -> String:
	var those: Array[String] = []
	for want in ball.with("homing").slice(0, 2):
		those.append(Ball.WITH.homing[want].what)
	return ("" if next else "what you aim at, or ") + " or ".join(those)


static func _shape(orders: Orders) -> Array[String]:
	var how: Array[String] = []
	if orders.orbits:
		var round_it := orders.circles() * orders.across * orders.along
		if round_it > 1:
			how.append("in %d pieces" % round_it)
	elif orders.across > 1 and orders.along > 1:
		how.append("%d wide and %d deep" % [orders.across, orders.along])
	elif orders.across > 1:
		how.append("%d side by side" % orders.across)
	elif orders.along > 1:
		how.append("%d in a line" % orders.along)
	if orders.up > 1:
		how.append("%d high" % orders.up)
	return how


static func _times(many: int) -> String:
	return "twice" if many == 2 else "%d times" % many


static func _where(ways: Dictionary[int, int]) -> String:
	if ways.size() == 1:
		return WAYS[ways.keys()[0]]
	if ways.size() == WAYS.size():
		return "every way at once"
	if ways.size() == 2:
		return "%s and %s at once" % [WAYS[ways.keys()[0]], WAYS[ways.keys()[1]]]
	return "%d ways at once" % ways.size()


## Things that happen one after another: "circles you once, then flies ahead".
static func _steps(does: Array[String]) -> String:
	if does.size() < 2:
		return "".join(does)
	return ", ".join(does.slice(0, -1)) + " and then " + does[-1]


static func _list(those: Array[String]) -> String:
	if those.size() < 2:
		return "".join(those)
	return ", ".join(those.slice(0, -1)) + " and " + those[-1]
