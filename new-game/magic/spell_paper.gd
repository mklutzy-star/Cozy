class_name SpellPaper
extends TouchZone
## The sheet the player draws on: a mark in the middle, then a ring round it.

signal mark_read(spell: String)
signal ring_closed
signal hint(title: String, body: String)

## The guide ring sits at 1.0; the sheet's edge is at 1.2.
const EDGE := 1.2
const RING_STARTS := 0.82
const BINS := 72
const WAIT_AFTER_STROKE := 0.85

var mark := ""
## A faint mark to copy.
var guide := ""
var pen := Vector2.ZERO

var _mark_strokes: Array[PackedVector2Array] = []
var _ring_strokes: Array[PackedVector2Array] = []
var _live := PackedVector2Array()
var _drawing := false
var _bins: Dictionary[int, bool] = {}
var _wait := 0.0


func _init() -> void:
	super()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func fresh() -> void:
	mark = ""
	_mark_strokes.clear()
	_ring_strokes.clear()
	_live.clear()
	_bins.clear()
	_drawing = false
	_wait = 0.0
	queue_redraw()


func strokes() -> Array[PackedVector2Array]:
	return _mark_strokes + _ring_strokes


func touch_down(at: Vector2) -> void:
	_wait = 0.0
	_drawing = true
	_live = PackedVector2Array([_on_sheet(at)])
	pen = _live[0]
	queue_redraw()


func touch_move(at: Vector2) -> void:
	var point := _on_sheet(at)
	if _drawing and point.distance_to(_live[-1]) > 0.012:
		_live.append(point)
		pen = point
		queue_redraw()


func touch_up(at: Vector2) -> void:
	touch_move(at)
	if not _drawing:
		return
	_drawing = false
	var stroke := _live
	_live = PackedVector2Array()
	if stroke[0].length() >= RING_STARTS:
		_judge()
		_ring_strokes.append(stroke)
		_fill_bins(stroke)
		_check_ring()
	else:
		if mark:
			# Drawing in the middle again starts the mark over.
			mark = ""
			_mark_strokes.clear()
		_mark_strokes.append(stroke)
		_wait = WAIT_AFTER_STROKE
	queue_redraw()


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_judge()


func _judge() -> void:
	_wait = 0.0
	if mark or _mark_strokes.is_empty():
		return
	mark = MarkReader.read(_mark_strokes)
	if mark:
		mark_read.emit(mark)
		if mark:
			_check_ring()
	else:
		forget_mark()
		hint.emit("The ink doesn't know that mark", "Copy one from the list. Tap it to see it on the paper.")


func forget_mark() -> void:
	mark = ""
	_mark_strokes.clear()
	queue_redraw()


func _check_ring() -> void:
	var left := BINS - _bins.size()
	if left > 1:
		if not _ring_strokes.is_empty():
			hint.emit("Keep going round", "You can lift your finger and carry on.")
	elif mark:
		ring_closed.emit()
	else:
		_ring_strokes.clear()
		_bins.clear()
		hint.emit("The ring closed on nothing", "Draw a mark in the middle first.")


## Notes which parts of the ring have been drawn.
func _fill_bins(stroke: PackedVector2Array) -> void:
	for n in stroke.size():
		var from := stroke[maxi(n - 1, 0)]
		var steps := maxi(ceili(from.distance_to(stroke[n]) / 0.03), 1)
		for k in steps + 1:
			var point := from.lerp(stroke[n], float(k) / steps)
			if point.length() > 0.74 and point.length() < 1.25:
				_bins[int(fposmod(point.angle(), TAU) / TAU * BINS) % BINS] = true


func _on_sheet(at: Vector2) -> Vector2:
	return ((at - global_position) / size * 2.0 - Vector2.ONE) * EDGE


func _to_screen(point: Vector2) -> Vector2:
	return (point / EDGE + Vector2.ONE) * size / 2.0


func _draw() -> void:
	draw_rect(Rect2(Vector2(6, 8), size), Color(0, 0, 0, 0.3))
	draw_texture_rect_region(ItemModels.SURFACES, Rect2(Vector2.ZERO, size), Rect2(0, 0, 64, 64), Color("f6eed8"))
	var radius := size.x / 2.0 / EDGE
	for n in 60:
		draw_arc(size / 2.0, radius, TAU * n / 60, TAU * (n + 0.5) / 60, 3, Color(0.24, 0.28, 0.4, 0.45), 3.0)
	if guide and not mark:
		draw_mark(self, guide, size / 2.0, radius * 0.6, Color(0.24, 0.28, 0.4, 0.22), 9.0)
	for stroke in strokes() + [_live]:
		_ink(stroke)


func _ink(stroke: PackedVector2Array) -> void:
	if stroke.is_empty():
		return
	var line := PackedVector2Array()
	for point in stroke:
		line.append(_to_screen(point))
	draw_circle(line[0], 6.0, Hud.INK)
	draw_circle(line[-1], 6.0, Hud.INK)
	if line.size() > 1:
		draw_polyline(line, Hud.INK, 12.0, true)


static func draw_mark(on: CanvasItem, id: String, middle: Vector2, reach: float, color: Color, width: float) -> void:
	for stroke: PackedVector2Array in MarkReader.marks[id]:
		var line := PackedVector2Array()
		for point in stroke:
			line.append(middle + point * reach)
		on.draw_polyline(line, color, width, true)
