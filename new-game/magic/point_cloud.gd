class_name PointCloud
extends RefCounted
## A drawing as a few even points, to set beside another. It is the $P method, so
## the order and direction of the strokes don't matter. Each point also knows which
## way its line runs, as Vector4(x, y, and twice the angle as a small arrow).

const POINTS := 32
## How much it counts which way the lines run.
const SLANT := 0.12


## Evenly spaced points along all the strokes.
static func along(strokes: Array[PackedVector2Array], points := POINTS) -> PackedVector4Array:
	var total := 0.0
	for stroke in strokes:
		for n in range(1, stroke.size()):
			total += stroke[n].distance_to(stroke[n - 1])
	var step := maxf(total, 0.001) / points
	var out := PackedVector4Array()
	var need := step / 2.0
	for stroke in strokes:
		for n in range(1, stroke.size()):
			var from := stroke[n - 1]
			var left := from.distance_to(stroke[n])
			var twice := (stroke[n] - from).angle() * 2.0
			while left >= need and left > 0.0 and out.size() < points:
				from = from.lerp(stroke[n], need / left)
				out.append(Vector4(from.x, from.y, cos(twice) * SLANT, sin(twice) * SLANT))
				left -= need
				need = step
			need -= left
	while out.size() < points:
		var last := strokes[-1][-1]
		out.append(out[-1] if out else Vector4(last.x, last.y, 0, 0))
	return out


## The same points round their middle, one unit across.
static func level(cloud: PackedVector4Array) -> PackedVector4Array:
	var low := Vector2(cloud[0].x, cloud[0].y)
	var high := low
	var middle := Vector2.ZERO
	for point in cloud:
		var at := Vector2(point.x, point.y)
		low = low.min(at)
		high = high.max(at)
		middle += at / cloud.size()
	var span := maxf(maxf(high.x - low.x, high.y - low.y), 0.001)
	var out := cloud.duplicate()
	for n in out.size():
		out[n] = Vector4((out[n].x - middle.x) / span, (out[n].y - middle.y) / span, out[n].z, out[n].w)
	return out


## How unlike two clouds are: 0 is the same. INF once it is sure to be over `most`.
static func gap(a: PackedVector4Array, b: PackedVector4Array, most := INF) -> float:
	var least := most
	for start in range(0, a.size(), 5):
		least = minf(least, _one_way(a, b, start, least))
		least = minf(least, _one_way(b, a, start, least))
	return least if least < most else INF


static func _one_way(a: PackedVector4Array, b: PackedVector4Array, start: int, most: float) -> float:
	var free := b.duplicate()
	var points := a.size()
	var sum := 0.0
	for k in points:
		var from := a[(start + k) % points]
		var near := 0
		var least := INF
		for n in free.size():
			var away := from.distance_squared_to(free[n])
			if away < least:
				least = away
				near = n
		free[near] = free[-1]
		free.resize(free.size() - 1)
		sum += sqrt(least) * (points - k) / points
		if sum >= most:
			return INF
	return sum
