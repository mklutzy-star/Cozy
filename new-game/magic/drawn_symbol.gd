class_name DrawnSymbol
extends RefCounted
## One symbol as the player drew it on the sheet.

var strokes: Array[PackedVector2Array] = []
## What it was read as, or "" while it isn't read, and how unlike that it is.
var id := ""
var gap := 0.0
## False when it does nothing to this mark. It may still turn into one that does.
var works := true
## Where on the sheet its middle is.
var spot := Vector2.ZERO
## The red symbol that it was drawn over, or the one that keeps its place.
var guide: SymbolGuides.Guide


func add(stroke: PackedVector2Array) -> void:
	strokes.append(stroke)
	spot = Symbols.middle(strokes)
	unread()


func unread() -> void:
	id = ""
	works = true


## How long its lines are, all together. A dot counts as a small circle.
func ink() -> float:
	return length(strokes, Symbols.UNIT)


static func length(lines: Array[PackedVector2Array], unit: float) -> float:
	var sum := 0.0
	for line in lines:
		var long := 0.0
		for n in range(1, line.size()):
			long += line[n - 1].distance_to(line[n])
		sum += maxf(long, unit * 0.6)
	return sum


## How near a stroke comes to these lines.
static func between(lines: Array[PackedVector2Array], stroke: PackedVector2Array) -> float:
	var least := INF
	for line in lines:
		for point in line:
			for other in stroke:
				least = minf(least, point.distance_squared_to(other))
	return sqrt(least)
