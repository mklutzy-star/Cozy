class_name DrawnSymbol
extends RefCounted
## One symbol as the player drew it on the sheet.

var strokes: Array[PackedVector2Array] = []
## What it was read as. "" is not read yet, and "half" is one line of two.
var id := ""
## Where it is, as an angle from the top.
var place := 0.0
## The player put it there. Otherwise it is where the book would have it.
var by_hand := true


func add(stroke: PackedVector2Array) -> void:
	strokes.append(stroke)
	place = Vector2.UP.angle_to(Symbols.middle(strokes))
	id = ""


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


## How near a stroke comes to it.
func away_from(stroke: PackedVector2Array) -> float:
	var least := INF
	for mine in strokes:
		for point in mine:
			for other in stroke:
				least = minf(least, point.distance_to(other))
	return least
