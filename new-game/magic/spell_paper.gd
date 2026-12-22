class_name SpellPaper
extends TouchZone
## The part of the book's right page that the player draws on: a mark in the
## middle, then a ring round it.

signal mark_read(spell: String)
signal ring_closed
signal signs_read(sign_name: String, count: int)
signal hint(title: String, body: String)

## The guide ring sits at 1.0; the sheet's edge is at 1.2.
const EDGE := 1.2
## A stroke this far out on average is part of the ring.
const RING_FROM := 0.86
## Signs sit between here and the ring.
const SIGNS_FROM := 0.45
const BINS := 72
const WAIT_AFTER_STROKE := 0.85
## The quill's line, at its thinnest and thickest, and the slant of its nib.
const THIN := 7.0
const THICK := 15.0
const NIB := 0.75

var mark := ""
## A faint mark to copy.
var guide := "": set = _set_guide
## The symbols to copy, wherever the player put them.
var guides := SymbolGuides.new()
var pen := Vector2.ZERO

var _mark_strokes: Array[PackedVector2Array] = []
var _ring_strokes: Array[PackedVector2Array] = []
var _sign_strokes: Array[PackedVector2Array] = []
var _live := PackedVector2Array()
var _drawing := false
var _bins: Dictionary[int, bool] = {}
var _wait := 0.0


func _init() -> void:
	super()
	guides.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(guides)


func _set_guide(value: String) -> void:
	if value != guide:
		guide = value
		_make_room()
		queue_redraw()


func fresh() -> void:
	mark = ""
	_mark_strokes.clear()
	_ring_strokes.clear()
	_sign_strokes.clear()
	_live.clear()
	_bins.clear()
	_drawing = false
	_wait = 0.0
	guides.forget_ink()
	_make_room()
	queue_redraw()


func strokes() -> Array[PackedVector2Array]:
	return _mark_strokes + _sign_strokes + _ring_strokes


## Shows what was drawn on another sheet.
func copy(other: SpellPaper) -> void:
	_mark_strokes = other.strokes()
	mark = other.mark
	set_process(false)


## The symbol that was drawn, and how many times: ["push", 2]. "" is none yet.
func symbols() -> Array:
	return SignReader.strongest(_sign_strokes, mark, guides.hints(_sign_strokes))


func forget_signs() -> void:
	_sign_strokes.clear()
	guides.forget_ink()
	queue_redraw()


## The ink was read as these symbols.
func note_symbols(sign_name: String) -> void:
	guides.follow(sign_name, _sign_strokes)


## Symbols keep clear of the mark that was drawn, or of the one to copy.
func _make_room() -> void:
	var lines := _mark_strokes.duplicate()
	if mark == "":
		lines.clear()
		for line: PackedVector2Array in MarkReader.marks.get(guide, []):
			lines.append(line * Transform2D(0.0, Vector2.ONE * 0.6, 0.0, Vector2.ZERO))
	guides.make_room(lines, mark if mark else guide)


func touch_down(at: Vector2) -> void:
	if guides.grab(on_sheet(at)):
		hint.emit("Slide it to where you want it", "Then draw over it. Off the page, it goes back in the book.")
		return
	_wait = 0.0
	_drawing = true
	_live = PackedVector2Array([on_sheet(at)])
	pen = _live[0]
	queue_redraw()


func touch_move(at: Vector2) -> void:
	var point := on_sheet(at)
	if guides.carrying():
		guides.carry(point)
		return
	if _drawing and point.distance_to(_live[-1]) > 0.012:
		_live.append(point)
		pen = point
		queue_redraw()


func touch_up(at: Vector2) -> void:
	touch_move(at)
	if guides.carrying():
		guides.let_go()
	if not _drawing:
		return
	_drawing = false
	var stroke := _live
	_live = PackedVector2Array()
	if _is_ring(stroke):
		_judge()
		_ring_strokes.append(stroke)
		_fill_bins(stroke)
		_check_ring()
	elif _is_sign(stroke):
		_judge()
		_sign_strokes.append(stroke)
		guides.note_ink(_sign_strokes)
		_wait = WAIT_AFTER_STROKE
	else:
		if mark:
			# Drawing in the middle again starts the mark over.
			mark = ""
			_mark_strokes.clear()
			forget_signs()
		_mark_strokes.append(stroke)
		_wait = WAIT_AFTER_STROKE
	queue_redraw()


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_judge()
			if _sign_strokes.is_empty():
				return
			if mark:
				var found := symbols()
				signs_read.emit(found[0], found[1])
			elif _mark_strokes.is_empty():
				hint.emit("Now the mark", "Draw it in the middle, then the ring round both.")


## Long and far out: the ring. It can be drawn in several goes.
func _is_ring(stroke: PackedVector2Array) -> bool:
	var out := 0.0
	for point in stroke:
		out += point.length() / stroke.size()
	var turned := 0.0
	for n in range(1, stroke.size()):
		turned += stroke[n - 1].angle_to(stroke[n])
	return out > RING_FROM or (out > 0.7 and absf(turned) > 1.2)


## Small, off to the side, and drawn once the mark is finished or over a guide.
func _is_sign(stroke: PackedVector2Array) -> bool:
	if SignReader.middle(stroke).length() < SIGNS_FROM or SignReader.extent(stroke) > 0.5:
		return false
	return mark != "" or guides.follows(stroke) or (not _mark_strokes.is_empty() and MarkReader.read(_mark_strokes) != "")


func _judge() -> void:
	_wait = 0.0
	if mark or _mark_strokes.is_empty():
		return
	mark = MarkReader.read(_mark_strokes)
	if mark:
		_make_room()
		mark_read.emit(mark)
		if mark:
			_check_ring()
	else:
		forget_mark()
		hint.emit("The ink doesn't know that mark", "Copy one from the left edge. Tap it to trace it here.")


## If the ring closes before the signs were judged, ones with no use are left out.
func _drop_useless_signs() -> void:
	if not _sign_strokes.is_empty() and not SpellBook.SIGNED.has(mark + "+" + symbols()[0]):
		_sign_strokes.clear()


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
		_drop_useless_signs()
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


## A place on the screen in the sheet's own measure.
func on_sheet(at: Vector2) -> Vector2:
	return ((at - global_position) / size * 2.0 - Vector2.ONE) * EDGE


func _to_screen(point: Vector2) -> Vector2:
	return (point / EDGE + Vector2.ONE) * size / 2.0


func _draw() -> void:
	var radius := size.x / 2.0 / EDGE
	for n in 60:
		draw_arc(size / 2.0, radius, TAU * n / 60, TAU * (n + 0.5) / 60, 3, Color(BookPrint.BLACK, 0.4), 3.0)
	if guide and not mark:
		draw_mark(self, guide, size / 2.0, radius * 0.6, Color(BookPrint.BLACK, 0.2), 9.0)
	for stroke in strokes() + [_live]:
		_ink(stroke)


## The ink runs a little smoother than the finger did, without rounding off the
## corners. A round spot at every joint keeps tight turns from growing thorns.
func _ink(stroke: PackedVector2Array) -> void:
	var from := Vector2.ZERO
	var wide := 0.0
	for n in stroke.size():
		var around := Vector2.ZERO
		var count := 0
		for k in range(maxi(n - 2, 0), mini(n + 3, stroke.size())):
			if stroke[k].distance_to(stroke[n]) < 0.045:
				around += stroke[k]
				count += 1
		var to := _to_screen(around / count)
		# A cut quill draws thick one way and thin the other.
		var way := stroke[mini(n + 1, stroke.size() - 1)] - stroke[maxi(n - 1, 0)]
		var nib := lerpf(THIN, THICK, absf(sin(way.angle() + NIB)))
		if n == 0:
			wide = nib
		else:
			var next := lerpf(wide, nib, clampf(from.distance_to(to) / THICK, 0.0, 0.6))
			draw_line(from, to, Hud.INK, minf(wide, next), true)
			wide = next
		draw_circle(to, wide / 2.0, Hud.INK, true, -1.0, true)
		from = to


static func draw_mark(on: CanvasItem, id: String, middle: Vector2, reach: float, color: Color, width: float) -> void:
	for stroke: PackedVector2Array in MarkReader.marks[id]:
		var line := PackedVector2Array()
		for point in stroke:
			line.append(middle + point * reach)
		on.draw_polyline(line, color, width, true)
