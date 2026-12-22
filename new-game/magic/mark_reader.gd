class_name MarkReader
extends RefCounted
## Tells which mark has been drawn. It compares clouds of points (the $P
## method), so the order and direction of the strokes don't matter.

const POINTS := 32
## Above this the drawing looks like none of the marks.
const TOO_FAR := 1.5

## Each mark's strokes, from -1 to 1, y down.
static var marks: Dictionary = {}
static var _clouds: Dictionary[String, PackedVector2Array] = {}


static func load_marks() -> void:
	if not marks.is_empty():
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://magic/marks.json"))
	for id: String in data:
		var strokes: Array[PackedVector2Array] = []
		for line: Array in data[id]:
			var stroke := PackedVector2Array()
			for point: Array in line:
				stroke.append(Vector2(point[0], point[1]))
			strokes.append(stroke)
		marks[id] = strokes
		_clouds[id] = _cloud(strokes)


## The spell whose mark is nearest, or "" if none is near enough.
static func read(strokes: Array[PackedVector2Array]) -> String:
	load_marks()
	var drawn := _cloud(strokes)
	var best := ""
	var least := TOO_FAR
	for id in _clouds:
		var gap := _gap(drawn, _clouds[id])
		if gap < least:
			least = gap
			best = id
	return best


## Evenly spaced points along all the strokes, centred and scaled to one size.
static func _cloud(strokes: Array[PackedVector2Array]) -> PackedVector2Array:
	var total := 0.0
	for stroke in strokes:
		for n in range(1, stroke.size()):
			total += stroke[n].distance_to(stroke[n - 1])
	var step := maxf(total, 0.001) / (POINTS - 1)
	var out := PackedVector2Array([strokes[0][0]])
	var need := step
	for stroke in strokes:
		for n in range(1, stroke.size()):
			var from := stroke[n - 1]
			var left := from.distance_to(stroke[n])
			while left >= need and left > 0.0 and out.size() < POINTS:
				from = from.lerp(stroke[n], need / left)
				out.append(from)
				left -= need
				need = step
			need -= left
	while out.size() < POINTS:
		out.append(strokes[-1][-1])
	var low := out[0]
	var high := out[0]
	var middle := Vector2.ZERO
	for point in out:
		low = low.min(point)
		high = high.max(point)
		middle += point / POINTS
	var span := maxf(maxf(high.x - low.x, high.y - low.y), 0.001)
	for n in POINTS:
		out[n] = (out[n] - middle) / span
	return out


static func _gap(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var least := INF
	for start in range(0, POINTS, 5):
		least = minf(least, minf(_one_way(a, b, start), _one_way(b, a, start)))
	return least


static func _one_way(a: PackedVector2Array, b: PackedVector2Array, start: int) -> float:
	var free := b.duplicate()
	var sum := 0.0
	for k in POINTS:
		var from := a[(start + k) % POINTS]
		var near := 0
		var least := INF
		for n in free.size():
			var away := from.distance_squared_to(free[n])
			if away < least:
				least = away
				near = n
		free.remove_at(near)
		sum += sqrt(least) * (POINTS - k) / POINTS
	return sum
