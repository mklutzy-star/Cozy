class_name PageMarks
extends RefCounted
## What each element and symbol of a page looks like and is called. It is all in
## page_marks.json, in the order the book shows them.

static var _all: Dictionary = {}
static var _strokes: Dictionary[String, Array] = {}


static func elements() -> Array:
	return _read().elements.keys()


static func symbols() -> Array:
	return _read().symbols.keys()


static func is_element(id: String) -> bool:
	return _read().elements.has(id)


static func facts(id: String) -> Dictionary:
	return _read().elements.get(id, _read().symbols.get(id, {}))


## One of an element's colours: "color", "pale" or "wash".
static func color(id: String, which := "color") -> Color:
	return Color(facts(id)[which])


## The colours of everything in a ball, run together.
static func mixed(ball: Ball, which := "color") -> Color:
	var sum := Vector3.ZERO
	for element in ball.parts:
		var one := color(element, which)
		sum += Vector3(one.r, one.g, one.b) * ball.parts[element] / ball.count()
	return Color(sum.x, sum.y, sum.z)


## Its lines, from -1 to 1 each way, y down.
static func strokes(id: String) -> Array[PackedVector2Array]:
	if not _strokes.has(id):
		var lines: Array[PackedVector2Array] = []
		for line: Array in facts(id).strokes:
			var stroke := PackedVector2Array()
			for point: Array in line:
				stroke.append(Vector2(point[0], point[1]))
			lines.append(stroke)
		_strokes[id] = lines
	return _strokes[id]


static func _read() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://magic/page_marks.json"))
	return _all
