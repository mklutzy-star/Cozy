class_name MarkReader
extends RefCounted
## Tells which element's mark has been drawn. It looks at how many lines there are
## and whether they close, and sets the drawing beside each mark point by point. The
## order and direction of the strokes don't matter, and lines may stop short. It
## knows an unfinished mark too, so that nobody has to draw one without a pause.

## How much a difference in the number of lines counts, and in how many of them
## close, next to the gap between clouds. Found by trying 9,000 shaky drawings.
const LINES := 0.65
const SHUT := 0.38
## Ends this near, as a share of the whole mark, are one line drawn in two goes.
const JOINS := 0.24
## Above this the drawing looks like none of the marks.
const TOO_FAR := 4.2
## How much likelier the mark is whose tab was tapped.
const LIKELIER := 0.5
## Below this there is no doubt that a mark is finished. Above it, it is unless one
## that is not looks this much nearer.
const CLEAR := 1.0
const NEARER := 0.6
## Two shapes that are closer than this are easily taken for each other.
const ALIKE := 1.2
## Less than this share of a mark doesn't tell yet which it will be.
const TELLING := 0.4
## Drawings are made this large before they are set beside each other.
const SIZE := 0.3
## Ink this near to a line of a faint mark was drawn along it.
const ALONG := 0.1
## A line across them makes these marks into others.
const GROWS := {"fire": "wind", "water": "earth"}

## Each mark's strokes, from -1 to 1, y down.
static var marks: Dictionary = {}
static var _known: Array[SymbolReader.Shape] = []
## What the marks look like before they are finished, and how much of its mark each
## of those is.
static var _parts: Array[SymbolReader.Shape] = []
static var _shares: Dictionary[SymbolReader.Shape, float] = {}


## What was drawn: the mark it is most like, or "", and how unlike that it is.
class Found:
	var id := ""
	var gap := TOO_FAR
	## There is nothing left to draw.
	var whole := false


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
		var one := SymbolReader.shape(_level(strokes))
		one.id = id
		_known.append(one)
	for id: String in marks:
		var lines: Array[PackedVector2Array] = marks[id]
		for some in range(1, (1 << lines.size()) - 1):
			var part: Array[PackedVector2Array] = []
			for n in lines.size():
				if some & (1 << n):
					part.append(lines[n])
			_add_part(part, id)
		if lines.size() == 1:
			# A triangle can be drawn one side at a time.
			for n in 3:
				_add_part([PackedVector2Array([lines[0][n], lines[0][n + 1]])], id)
				_add_part([PackedVector2Array([lines[0][n], lines[0][n + 1], lines[0][(n + 2) % 3]])], id)


## Part of a mark. One that looks much the same in several marks belongs to that of
## which it is by far the most, or else to none.
static func _add_part(strokes: Array[PackedVector2Array], id: String) -> void:
	var share := DrawnSymbol.length(strokes, 0.0) / DrawnSymbol.length(marks[id], 0.0)
	var part := SymbolReader.shape(_level(strokes))
	part.id = id if share > TELLING else ""
	for other in _known + _parts:
		if _gap(part, part, other, ALIKE) < ALIKE:
			if _shares.has(other) and other.id != id:
				if share > _shares[other] * 2.0:
					other.id = part.id
				elif share > _shares[other] / 2.0:
					other.id = ""
				_shares[other] = maxf(_shares[other], share)
			return
	_parts.append(part)
	_shares[part] = share


## Reads these strokes. `meant` is the one whose tab was tapped.
static func look(strokes: Array[PackedVector2Array], meant := "") -> Found:
	load_marks()
	var level := _level(strokes)
	var drawn := SymbolReader.shape(level)
	var joined := SymbolReader.shape(SymbolReader.joined(level, JOINS * SIZE))
	var best := Found.new()
	for known in _known:
		var likelier := LIKELIER if known.id == meant else 0.0
		var gap := _gap(drawn, joined, known, best.gap + likelier) - likelier
		if gap < best.gap:
			best.id = known.id
			best.gap = gap
			best.whole = true
	if best.gap > CLEAR:
		for part in _parts:
			var gap := _gap(drawn, joined, part, best.gap - NEARER) + NEARER
			if gap < best.gap:
				best.id = part.id
				best.gap = gap
				best.whole = false
	return best


## How unlike a drawing is to one of these. INF once it is sure to be over `most`.
static func _gap(drawn: SymbolReader.Shape, joined: SymbolReader.Shape, known: SymbolReader.Shape, most: float) -> float:
	var off := minf(_plain_gap(drawn, known), _plain_gap(joined, known))
	if off >= most:
		return INF
	return off + minf(PointCloud.gap(drawn.cloud, known.cloud, most - off), PointCloud.gap(joined.cloud, known.cloud, most - off))


static func _plain_gap(a: SymbolReader.Shape, b: SymbolReader.Shape) -> float:
	return LINES * minf(absf(a.lines - b.lines), 3.0) + SHUT * minf(absf(a.shut - b.shut), 2.0)


static func _level(strokes: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var small: Array[PackedVector2Array] = []
	var scaled := Transform2D(0.0, Vector2.ONE * SIZE / maxf(Symbols.extent(strokes), 0.01), 0.0, Vector2.ZERO)
	for stroke in strokes:
		small.append(scaled * stroke)
	return SymbolReader.steadied(small)


## How much of this stroke lies along the lines of a faint mark, from 0 to 1.
static func along(stroke: PackedVector2Array, faint: Array[PackedVector2Array]) -> float:
	var on := 0
	for point in stroke:
		on += int(faint.any(func(line: PackedVector2Array) -> bool:
			for n in range(1, line.size()):
				if point.distance_to(Geometry2D.get_closest_point_to_segment(point, line[n - 1], line[n])) < ALONG:
					return true
			return false))
	return float(on) / stroke.size()
