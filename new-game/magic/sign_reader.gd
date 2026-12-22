class_name SignReader
extends RefCounted
## Reads the small signs drawn between the mark and the ring. A sign's meaning
## depends on which way it faces, seen from the middle of the drawing.

## Turned over, a sign means the opposite.
const NAMES := {"push": "Push", "pull": "Pull", "part": "Part", "join": "Join", "rise": "Rise", "rest": "Rest"}
## What each does to a spell, as the book of marks puts it.
const MEANS := {
	"push": "Sends it away from you", "pull": "Draws things in", "part": "Opens things up", "join": "Brings things together",
	"rise": "Lifts things up", "rest": "Keeps it still or close",
}
## These are drawn on both sides of the mark, and the two together count as one.
const ON_BOTH_SIDES := ["part", "join"]
## The strokes of each sign, with y pointing out from the middle of the ring.
const SHAPES := {
	"push": [[[-0.13, 0.65], [0.0, 0.82], [0.13, 0.65]]],
	"pull": [[[-0.13, 0.82], [0.0, 0.65], [0.13, 0.82]]],
	"part": [[[-0.05, 0.63], [-0.13, 0.85]], [[0.05, 0.63], [0.13, 0.85]]],
	"join": [[[-0.13, 0.63], [-0.05, 0.85]], [[0.13, 0.63], [0.05, 0.85]]],
	"rise": [[[0.0, 0.63], [0.0, 0.87]]],
	"rest": [[[-0.14, 0.74], [0.14, 0.74]]],
}
## How far round the ring two strokes can be and still make one sign.
const PAIRED := 0.5
## How far a V's corner stands out, as a share of its width.
const V_BEND := 0.66
## How much wider apart two strokes are at one end than at the other, as a share
## of both: 0 is side by side, 1 is touching.
const LEAN := 0.44
## How much likelier a sign is when it works on the element. A shaky hand is read
## as what it was most likely meant to be. The same goes for what a guide showed.
const LIKELIER := 0.45


## Every sign found, one name for each. `meant` is what a guide showed where each
## stroke is, if there was one.
static func read(strokes: Array[PackedVector2Array], spell := "", meant: Array[String] = []) -> Array[String]:
	var found: Array[String] = []
	var left := strokes.duplicate()
	var guides := meant.duplicate()
	guides.resize(left.size())
	while not left.is_empty():
		var stroke: PackedVector2Array = left.pop_back()
		var guide: String = guides.pop_back()
		var twin := _twin(stroke, guide, left, guides)
		if twin < 0 and (guide in ON_BOTH_SIDES or _is_half(stroke, spell)):
			continue
		var gaps := {}
		if twin < 0:
			gaps = _one(stroke)
		else:
			gaps = _two(stroke, left.pop_at(twin))
			guides.remove_at(twin)
		var best := ""
		for sign_name: String in gaps:
			if SpellBook.SIGNED.has(spell + "+" + sign_name):
				gaps[sign_name] -= LIKELIER
			if sign_name == guide:
				gaps[sign_name] -= LIKELIER
			if best == "" or gaps[sign_name] < gaps[best]:
				best = sign_name
		found.append(best)
	return found


## The sign drawn most often, and how many times: ["push", 3]. It is "half" while
## there is only one line of a sign that takes two.
static func strongest(strokes: Array[PackedVector2Array], spell := "", meant: Array[String] = []) -> Array:
	var best := ["" if strokes.is_empty() else "half", 0]
	var found := read(strokes, spell, meant)
	for sign_name in found:
		if found.count(sign_name) > best[1]:
			best = [sign_name, found.count(sign_name)]
	if best[0] in ON_BOTH_SIDES:
		best[1] = ceili(best[1] / 2.0)
	return best


## How far a single stroke is from each sign: 0 is just like it.
static func _one(stroke: PackedVector2Array) -> Dictionary:
	var bend := _bend(stroke)
	var across := _across(stroke)
	return {
		"push": maxf(1.0 - bend, 0.0),
		"pull": maxf(1.0 + bend, 0.0),
		"rise": absf(bend) + across,
		"rest": absf(bend) + 1.0 - across,
	}


## The same for two strokes that stand side by side. A V can be drawn as two.
static func _two(a: PackedVector2Array, b: PackedVector2Array) -> Dictionary:
	var outer := _end(a, true).distance_to(_end(b, true))
	var inner := _end(a, false).distance_to(_end(b, false))
	var lean := (outer - inner) / maxf(outer + inner, 0.01)
	return {
		"part": absf(lean - LEAN),
		"join": absf(lean + LEAN),
		"pull": absf(lean - 1.0),
		"push": absf(lean + 1.0),
		"rise": absf(lean) + LEAN,
	}


## The stroke that makes one sign with this one, or -1.
static func _twin(stroke: PackedVector2Array, guide: String, others: Array[PackedVector2Array], guides: Array[String]) -> int:
	var nearest := -1
	var least := PAIRED
	if guide in ON_BOTH_SIDES or _is_bar(stroke):
		for n in others.size():
			var away := absf(middle(stroke).angle_to(middle(others[n])))
			if away < least and (guides[n] in ON_BOTH_SIDES or _is_bar(others[n])):
				least = away
				nearest = n
	return nearest


## Straight enough, and running more out than across.
static func _is_bar(stroke: PackedVector2Array) -> bool:
	return _across(stroke) < 0.6 and absf(_bend(stroke)) < 0.75


## A lone bar means nothing on an element whose only use for it is in a pair.
static func _is_half(stroke: PackedVector2Array, spell: String) -> bool:
	var paired := SpellBook.SIGNED.has(spell + "+part") or SpellBook.SIGNED.has(spell + "+join")
	return paired and not SpellBook.SIGNED.has(spell + "+rise") and _is_bar(stroke)


## 1 for a V that points out from the middle, -1 for one that points in, 0 for a
## straight line. It goes by the space under the stroke, so that a wobble or a
## hook at the end doesn't count for much.
static func _bend(stroke: PackedVector2Array) -> float:
	var line := _from_middle(stroke)
	var chord := line[-1] - line[0]
	var space := 0.0
	for n in range(1, line.size()):
		space += (line[n - 1] - line[0]).cross(line[n] - line[0])
	return clampf(chord.orthogonal().normalized().y * space / maxf(chord.length_squared(), 0.0001) / V_BEND, -1.2, 1.2)


## 0 for a stroke that runs out from the middle, 1 for one that lies across.
static func _across(stroke: PackedVector2Array) -> float:
	var line := _from_middle(stroke)
	var way := (line[-1] - line[0]).abs()
	return way.x / maxf(way.x + way.y, 0.001)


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


## Where a sign goes round this mark unless the player wants it elsewhere, as an
## angle from the top.
static func usual_place(sign_name: String, spell := "") -> float:
	# Nature's mark has arms where the others leave room, so its signs go between.
	return (PI / 2.0 if sign_name in ON_BOTH_SIDES else 0.0) + (PI / 4.0 if spell == "nature" else 0.0)


## The strokes of a sign as it should be drawn at this place.
static func at(sign_name: String, place: float) -> Array[PackedVector2Array]:
	var strokes: Array[PackedVector2Array] = []
	for side: float in [place, place + PI] if sign_name in ON_BOTH_SIDES else [place]:
		for line: Array in SHAPES[sign_name]:
			var stroke := PackedVector2Array()
			for point: Array in line:
				# y is down on the paper, so out from the middle is up at the top.
				stroke.append(Vector2(point[0], -point[1]).rotated(side))
			strokes.append(stroke)
	return strokes


static func model(sign_name: String, spell := "") -> Array[PackedVector2Array]:
	return at(sign_name, usual_place(sign_name, spell))
