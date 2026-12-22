class_name SignReader
extends RefCounted
## Reads the small signs drawn between the mark and the ring. A sign's meaning
## depends on which way it faces, seen from the middle of the drawing.

## Turned over, a sign means the opposite.
const NAMES := {"push": "Push", "pull": "Pull", "part": "Part", "join": "Join", "rise": "Rise", "rest": "Rest"}
## How far round the ring two strokes can be and still make one sign.
const PAIRED := 0.5
const BENT := 0.22


## Every sign found, one name for each.
static func read(strokes: Array[PackedVector2Array]) -> Array[String]:
	var found: Array[String] = []
	var bars: Array[PackedVector2Array] = []
	for stroke in strokes:
		var seen := _from_middle(stroke)
		var chord := seen[-1] - seen[0]
		var most := 0.0
		for point in seen:
			var off := (point - seen[0]).cross(chord) / maxf(chord.length(), 0.01)
			if absf(off) > absf(most):
				most = off
		if absf(most) > BENT * chord.length():
			# Bent like a V: the corner points out from the middle, or in.
			var corner := (seen[0] + seen[-1]) / 2.0 + chord.orthogonal().normalized() * most
			found.append("push" if corner.y > (seen[0].y + seen[-1].y) / 2.0 else "pull")
		else:
			bars.append(stroke)
	while not bars.is_empty():
		var bar: PackedVector2Array = bars.pop_back()
		var twin := -1
		for n in bars.size():
			if absf(middle(bar).angle_to(middle(bars[n]))) < PAIRED:
				twin = n
		if twin >= 0:
			var other: PackedVector2Array = bars.pop_at(twin)
			var outer := _end(bar, true).distance_to(_end(other, true))
			var inner := _end(bar, false).distance_to(_end(other, false))
			found.append("part" if outer > inner else "join")
		else:
			var line := _from_middle(bar)
			var way := (line[-1] - line[0]).abs()
			found.append("rise" if way.y > way.x else "rest")
	return found


## The sign drawn most often, and how many times: ["push", 3].
static func strongest(strokes: Array[PackedVector2Array]) -> Array:
	var best := ["", 0]
	var found := read(strokes)
	for sign_name in found:
		if found.count(sign_name) > best[1]:
			best = [sign_name, found.count(sign_name)]
	return best


static func middle(stroke: PackedVector2Array) -> Vector2:
	var low := stroke[0]
	var high := stroke[0]
	for point in stroke:
		low = low.min(point)
		high = high.max(point)
	return (low + high) / 2.0


static func extent(stroke: PackedVector2Array) -> float:
	var low := stroke[0]
	var high := stroke[0]
	for point in stroke:
		low = low.min(point)
		high = high.max(point)
	return maxf(high.x - low.x, high.y - low.y)


## The stroke turned so that y points straight out from the middle of the ring.
static func _from_middle(stroke: PackedVector2Array) -> PackedVector2Array:
	var out := middle(stroke).normalized()
	var turned := PackedVector2Array()
	for point in stroke:
		turned.append(Vector2(point.dot(out.orthogonal()), point.dot(out)))
	return turned


static func _end(stroke: PackedVector2Array, outer: bool) -> Vector2:
	return stroke[0] if (stroke[0].length() > stroke[-1].length()) == outer else stroke[-1]


## The strokes of a sign as it should be drawn round this mark. Some signs take two
## places on the ring.
static func model(sign_name: String, spell := "") -> Array[PackedVector2Array]:
	var shape: Array = {
		"push": [[[-0.09, 0.62], [0.0, 0.74], [0.09, 0.62]]],
		"pull": [[[-0.09, 0.75], [0.0, 0.63], [0.09, 0.75]]],
		"part": [[[-0.035, 0.6], [-0.09, 0.76]], [[0.035, 0.6], [0.09, 0.76]]],
		"join": [[[-0.09, 0.6], [-0.035, 0.76]], [[0.09, 0.6], [0.035, 0.76]]],
		"rise": [[[0.0, 0.6], [0.0, 0.78]]],
		"rest": [[[-0.1, 0.69], [0.1, 0.69]]],
	}[sign_name]
	var places: Array = [-PI / 2.0, PI / 2.0] if sign_name in ["part", "join"] else [0.0]
	# Nature's mark has arms where the others leave room, so its signs go between.
	var aside := PI / 4.0 if spell == "nature" else 0.0
	var strokes: Array[PackedVector2Array] = []
	for place: float in places:
		for line: Array in shape:
			var stroke := PackedVector2Array()
			for point: Array in line:
				# y is down on the paper, so out from the middle is up at the top.
				stroke.append(Vector2(point[0], -point[1]).rotated(place + aside))
			strokes.append(stroke)
	return strokes
