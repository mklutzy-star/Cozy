class_name SpellPaper
extends RefCounted
## The mark of one of the old spells, which are only in the debug menu now.

const EDGE := PagePlan.EDGE
## How large the mark is, beside the ring.
const MARK := 0.5


static func draw_mark(on: CanvasItem, id: String, middle: Vector2, reach: float, color: Color, width: float) -> void:
	for stroke: PackedVector2Array in MarkReader.marks[id]:
		var line := PackedVector2Array()
		for point in stroke:
			line.append(middle + point * reach)
		on.draw_polyline(line, color, width, true)
