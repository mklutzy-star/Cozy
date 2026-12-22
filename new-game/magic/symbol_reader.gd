class_name SymbolReader
extends RefCounted
## Tells which symbol somebody drew. It first looks at a few plain things, such as
## how many lines there are and whether they close, and then compares the likeliest
## ones point by point. Whatever is like none of them is a Whim.

## How much a difference in each plain thing counts, next to the gap between clouds.
const LINES := 0.95
const DOTS := 0.8
const TURNS := 1.35
const SHUT := 1.15
const HAND := 1.45
## A stroke smaller than this, as a share of the whole symbol, is a dot.
const DOT := 0.26
const OPEN_FROM := 0.26
const OPEN_TO := 0.56
## The points of the cloud that each dot gets, however it was drawn.
const DOT_POINTS := 3
## Points along a line, for counting how often it goes round.
const LINE_POINTS := 26
## Ends this near, as a share of the whole symbol, are one line drawn in two goes.
const JOINS := 0.14
## A line that crosses itself this often is a scribble, and so is anything this
## unlike every symbol.
const SCRIBBLED := 6
const TOO_FAR := 5.0
## How many of the likeliest are looked at closely.
const CLOSELY := 14
## How much likelier a sign is when it works on the element, and a symbol when a
## guide showed it. A shaky hand is read as what it was most likely meant to be.
const LIKELIER := 0.45
const STEADY := 0.02
const SMOOTH := 4

static var _known: Array[Shape] = []


## What is plain about a drawing, and its cloud of points.
class Shape:
	var id := ""
	var lines := 0.0
	var dots := 0.0
	## How many times its lines go round, all together.
	var turns := 0.0
	## How many of its lines close.
	var shut := 0.0
	## Which way a spiral winds from the inside out: 1 or -1. Otherwise 0.
	var hand := 0
	var scribbled := false
	var cloud := PackedVector4Array()

	func plain_gap(other: Shape) -> float:
		return SymbolReader.LINES * minf(absf(lines - other.lines), 3.0) + SymbolReader.DOTS * minf(absf(dots - other.dots), 3.0) \
			+ SymbolReader.TURNS * minf(absf(turns - other.turns), 1.5) + SymbolReader.SHUT * minf(absf(shut - other.shut), 2.0) \
			+ (SymbolReader.HAND if hand * other.hand < 0 else 0.0)


## The symbol that these strokes on the sheet are most like. `meant` is what a
## guide showed there.
static func read(strokes: Array[PackedVector2Array], spell := "", meant := "") -> String:
	var turned: Array[PackedVector2Array] = []
	var place := Vector2.UP.angle_to(Symbols.middle(strokes))
	for stroke in strokes:
		turned.append(Transform2D(-place, Vector2.ZERO) * stroke)
	turned = _steadied(turned)
	var drawn := shape(turned)
	# Lines whose ends meet may be one line that was drawn in several goes.
	var joined := shape(_joined(turned, JOINS * Symbols.extent(turned)))
	if drawn.scribbled:
		return "whim"
	var likeliest: Array[Array] = []
	for known in _all():
		var off := minf(drawn.plain_gap(known), joined.plain_gap(known))
		if known.id == meant:
			off -= LIKELIER
		if SpellBook.SIGNED.has(spell + "+" + known.id):
			off -= LIKELIER
		likeliest.append([off, known])
	likeliest.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var best := "whim"
	var least := TOO_FAR
	for n in CLOSELY:
		var off: float = likeliest[n][0]
		if off < least:
			var all := off + PointCloud.gap(drawn.cloud, likeliest[n][1].cloud, least - off)
			if all < least:
				least = all
				best = likeliest[n][1].id
	return best


## What is plain about these strokes. Up means out from the middle of the ring.
static func shape(strokes: Array[PackedVector2Array]) -> Shape:
	var found := Shape.new()
	var span := maxf(Symbols.extent(strokes), 0.001)
	var lines: Array[PackedVector2Array] = []
	var dots: Array[Vector2] = []
	for stroke in strokes:
		var small := 1.0 - smoothstep(DOT - 0.09, DOT + 0.09, Symbols.extent([stroke]) / span) if strokes.size() > 1 else 0.0
		found.dots += small
		found.lines += 1.0 - small
		if small > 0.5:
			dots.append(Symbols.middle([stroke]))
		else:
			lines.append(stroke)
	for line in lines:
		var even := _even(line, LINE_POINTS)
		var turned := _turned(even)
		found.turns += absf(turned) / TAU
		found.shut += _shut(line)
		if absf(turned) > 1.4 * TAU:
			found.hand = _hand(even, turned)
		found.scribbled = found.scribbled or _crossings(line) >= SCRIBBLED
	found.cloud = PointCloud.level(_cloud(lines, dots))
	return found


static func _all() -> Array[Shape]:
	if _known.is_empty():
		for id: String in Symbols.SIGNS.keys() + Symbols.modifiers().keys():
			if id == "whim":
				continue
			for other: bool in [false, true]:
				if not other or Symbols.facts(id).has("other_way"):
					var small: Array[PackedVector2Array] = []
					for stroke in Symbols.strokes(id, other):
						small.append(Transform2D(0.0, Vector2.ONE * Symbols.UNIT, 0.0, Vector2.ZERO) * stroke)
					var one := shape(_steadied(small))
					one.id = id
					_known.append(one)
	return _known


## Lines whose ends meet are one line that was drawn in several goes.
static func _joined(lines: Array[PackedVector2Array], near: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = lines.duplicate()
	var n := 0
	while n < out.size():
		var met := false
		for k in range(n + 1, out.size()):
			if _shut(out[n]) > 0.5 or _shut(out[k]) > 0.5:
				continue
			for ways: Array in [[false, false], [false, true], [true, false], [true, true]]:
				var a: PackedVector2Array = out[n].duplicate()
				var b: PackedVector2Array = out[k].duplicate()
				if ways[0]:
					a.reverse()
				if ways[1]:
					b.reverse()
				if a[-1].distance_to(b[0]) < near:
					a.append_array(b)
					out[n] = a
					out.remove_at(k)
					met = true
					break
			if met:
				break
		if not met:
			n += 1
	return out


## 1 for a line that ends where it began, 0 for one that doesn't come near.
static func _shut(line: PackedVector2Array) -> float:
	if line.size() < 4:
		return 0.0
	return 1.0 - smoothstep(OPEN_FROM, OPEN_TO, line[0].distance_to(line[-1]) / maxf(Symbols.extent([line]), 0.001))


## How far the line turns from its start to its end, in radians. Going straight
## back on itself doesn't count, since that could be either way round.
static func _turned(line: PackedVector2Array) -> float:
	var sum := 0.0
	for n in range(1, line.size() - 1):
		var turn := (line[n] - line[n - 1]).angle_to(line[n + 1] - line[n])
		if absf(turn) < 2.5:
			sum += turn
	return sum


static func _hand(line: PackedVector2Array, turned: float) -> int:
	var middle := Vector2.ZERO
	for point in line:
		middle += point / line.size()
	var start := line[0].distance_to(middle)
	var end := line[-1].distance_to(middle)
	if absf(start - end) < 0.2 * Symbols.extent([line]):
		return 0
	return int(signf(turned) * signf(end - start))


static func _crossings(line: PackedVector2Array) -> int:
	var even := _even(line, 44)
	var count := 0
	for n in range(1, even.size()):
		for k in range(n + 2, even.size()):
			if Geometry2D.segment_intersects_segment(even[n - 1], even[n], even[k - 1], even[k]) != null:
				count += 1
	return count


## Evenly spaced points from one end of a line to the other.
static func _even(line: PackedVector2Array, points: int) -> PackedVector2Array:
	var total := 0.0
	for n in range(1, line.size()):
		total += line[n].distance_to(line[n - 1])
	var step := maxf(total, 0.001) / (points - 1)
	var out := PackedVector2Array([line[0]])
	var need := step
	for n in range(1, line.size()):
		var from := line[n - 1]
		var left := from.distance_to(line[n])
		while left >= need and out.size() < points - 1:
			from = from.lerp(line[n], need / left)
			out.append(from)
			left -= need
			need = step
		need -= left
	while out.size() < points:
		out.append(line[-1])
	return out


## The same strokes with the tremble taken out: each point goes to the middle of
## those just before and after it.
static func _steadied(strokes: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for stroke in strokes:
		var length := 0.0
		for n in range(1, stroke.size()):
			length += stroke[n].distance_to(stroke[n - 1])
		if stroke.size() < 3 or length < 0.05:
			out.append(stroke)
			continue
		var even := _even(stroke, clampi(ceili(length / STEADY), 3, 120))
		for times in SMOOTH:
			var before := even.duplicate()
			for n in range(1, even.size() - 1):
				even[n] = (before[n - 1] + before[n] * 2.0 + before[n + 1]) / 4.0
		out.append(even)
	return out


static func _cloud(lines: Array[PackedVector2Array], dots: Array[Vector2]) -> PackedVector4Array:
	var out := PackedVector4Array()
	@warning_ignore("integer_division")
	var each := DOT_POINTS if not lines.is_empty() else PointCloud.POINTS / dots.size()
	for dot in dots:
		for n in mini(each, PointCloud.POINTS - out.size() - (0 if lines.is_empty() else 4)):
			out.append(Vector4(dot.x, dot.y, 0, 0))
	if not lines.is_empty():
		out.append_array(PointCloud.along(lines, PointCloud.POINTS - out.size()))
	while out.size() < PointCloud.POINTS:
		out.append(out[-1])
	return out
