class_name MarkReader
extends RefCounted
## The marks of the seven old elements. They are only drawn on spells from the debug
## menu now.

## Each mark's strokes, from -1 to 1, y down.
static var marks: Dictionary = {}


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
