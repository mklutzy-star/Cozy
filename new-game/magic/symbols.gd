class_name Symbols
extends RefCounted
## Every symbol that can go round a mark. Six of them, the signs, choose which
## spell the mark makes. The rest are modifiers: each changes one thing about any
## spell, and any number of them can go on one ring. Their words and shapes are in
## modifiers.json.

## Turned over, a sign means the opposite.
const SIGNS := {
	"push": {name = "Push", does = "Sends it away from you", strokes = [[[-0.85, 0.6], [0.0, -0.6], [0.85, 0.6]]]},
	"pull": {name = "Pull", does = "Draws things in", strokes = [[[-0.85, -0.6], [0.0, 0.6], [0.85, -0.6]]]},
	"part": {name = "Part", does = "Opens things up", strokes = [[[-0.32, 0.8], [-0.85, -0.8]], [[0.32, 0.8], [0.85, -0.8]]]},
	"join": {name = "Join", does = "Brings things together", strokes = [[[-0.85, 0.8], [-0.32, -0.8]], [[0.85, 0.8], [0.32, -0.8]]]},
	"rise": {name = "Rise", does = "Lifts things up", strokes = [[[0.0, 0.85], [0.0, -0.85]]]},
	"rest": {name = "Rest", does = "Keeps it still or close", strokes = [[[-0.9, 0.0], [0.9, 0.0]]]},
}
## These are drawn on both sides of the mark, and the two together count as one.
const ON_BOTH_SIDES := ["part", "join"]
## How far out their middles are, where the ring is 1.0 from the middle of the
## sheet, and what one unit of their strokes comes to there.
const OUT := 0.77
const UNIT := 0.158

## The modifiers that do something so far. The book prints the others pale.
const READY: Array[String] = ["linger", "flash", "keep", "knot", "parcel", "leap"]

static var _modifiers: Dictionary = {}
static var _strokes: Dictionary[String, Array] = {}


## Every modifier, as modifiers.json has it: name, set, does, example, says.
static func modifiers() -> Dictionary:
	if _modifiers.is_empty():
		_modifiers = JSON.parse_string(FileAccess.get_file_as_string("res://magic/modifiers.json")).symbols
	return _modifiers


## The modifiers of one set: "alchemy", "original" or "first eight".
static func in_set(which: String) -> Array[String]:
	var those: Array[String] = []
	for id: String in modifiers():
		if modifiers()[id].set == which:
			those.append(id)
	return those


static func facts(id: String) -> Dictionary:
	return SIGNS[id] if SIGNS.has(id) else modifiers()[id]


static func title(id: String) -> String:
	return facts(id).name


## Its strokes from -1 to 1, y down, with up meaning out from the middle. Some
## have a second shape that means the same.
static func strokes(id: String, other := false) -> Array[PackedVector2Array]:
	var key := id + ("+" if other else "")
	if not _strokes.has(key):
		var lines: Array[PackedVector2Array] = []
		var from: Dictionary = facts(id).other_way if other else facts(id)
		for line: Array in from.get("strokes", []) if from.get("strokes") else _scribble():
			var stroke := PackedVector2Array()
			for point: Array in line:
				stroke.append(Vector2(point[0], point[1]))
			lines.append(stroke)
		_strokes[key] = lines
	return _strokes[key]


## Whim has no shape of its own. This is how it is printed.
static func _scribble() -> Array:
	var line := []
	for n in 46:
		var t := n / 45.0
		line.append([sin(t * 19.0 + 0.5) * (0.85 - 0.25 * t), cos(t * 13.0 + 1.0) * (0.35 + 0.5 * t) - 0.1])
	return [line]


## The angles, from the top, at which it has to be drawn when it goes here.
static func sides(id: String, place: float) -> Array[float]:
	return [place, place + PI] if id in ON_BOTH_SIDES else [place]


## Its strokes on the sheet, turned to face out from this place.
static func at(id: String, place: float) -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	for side in sides(id, place):
		var turn := Transform2D(side, Vector2.UP.rotated(side) * OUT) * Transform2D(0.0, Vector2.ONE * UNIT, 0.0, Vector2.ZERO)
		for stroke in strokes(id):
			lines.append(turn * stroke)
	return lines


## Where a symbol goes unless the player wants it elsewhere.
static func usual_place(id: String) -> float:
	return PI / 2.0 if id in ON_BOTH_SIDES else 0.0


## The middle of a drawn stroke, or of several.
static func middle(lines: Array[PackedVector2Array]) -> Vector2:
	return box(lines).get_center()


## How large it was drawn.
static func extent(lines: Array[PackedVector2Array]) -> float:
	return maxf(box(lines).size.x, box(lines).size.y)


static func box(lines: Array[PackedVector2Array]) -> Rect2:
	var all := Rect2(lines[0][0], Vector2.ZERO)
	for line in lines:
		for point in line:
			all = all.expand(point)
	return all
