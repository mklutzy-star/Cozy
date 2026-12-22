class_name SpellPaper
extends TouchZone
## The part of the book's right page that the player draws on: a mark in the
## middle, then a ring round it.

signal mark_read(spell: String)
signal ring_closed
signal symbol_read(drawn: DrawnSymbol)
signal hint(title: String, body: String)

## The guide ring sits at 1.0; the sheet's edge is at 1.2.
const EDGE := 1.2
## How large the mark to copy is, beside the ring.
const MARK := 0.5
## A stroke this far out on average is part of the ring. A short one might still
## be the outer end of a symbol, up to here.
const RING_FROM := 0.86
const RING_SURELY := 0.95
## Symbols sit between here and the ring, and aren't larger than this.
const SYMBOLS_FROM := 0.52
const LARGEST := 0.5
## Strokes this near to each other make one symbol, if their middles are also this
## close seen from the middle of the ring.
const TOGETHER := 0.22
const BESIDE := 0.3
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
## What has been drawn round the mark, in the order it was drawn.
var symbols: Array[DrawnSymbol] = []
var pen := Vector2.ZERO

var _mark_strokes: Array[PackedVector2Array] = []
var _ring_strokes: Array[PackedVector2Array] = []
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
	symbols.clear()
	_live.clear()
	_bins.clear()
	_drawing = false
	_wait = 0.0
	guides.forget_ink()
	_make_room()
	queue_redraw()


## Takes back the last stroke. False if there is nothing on the sheet.
func undo() -> bool:
	_wait = 0.0
	if not _ring_strokes.is_empty():
		_ring_strokes.pop_back()
		_bins.clear()
		for stroke in _ring_strokes:
			_fill_bins(stroke)
	elif not symbols.is_empty():
		forget(symbols[-1])
	elif not _mark_strokes.is_empty():
		mark = ""
		_mark_strokes.clear()
		_make_room()
	else:
		return false
	queue_redraw()
	return true


func strokes() -> Array[PackedVector2Array]:
	var all := _mark_strokes.duplicate()
	for drawn in symbols:
		all.append_array(drawn.strokes)
	return all + _ring_strokes


## Shows what was drawn on another sheet.
func copy(other: SpellPaper) -> void:
	_mark_strokes = other.strokes()
	mark = other.mark
	set_process(false)


## The one of the six signs that was drawn most, and how many times. The last one
## drawn wins if two are even. Only those that work on the mark count.
func sign_drawn() -> Array:
	var best := ["", 0]
	for n in range(symbols.size() - 1, -1, -1):
		var id := symbols[n].id
		var times := symbols.filter(func(drawn: DrawnSymbol) -> bool: return drawn.id == id).size()
		if SpellBook.SIGNED.has(mark + "+" + id) and times > best[1]:
			best = [id, times]
	if best[0] in Symbols.ON_BOTH_SIDES:
		best[1] = ceili(best[1] / 2.0)
	return best


## Every modifier that was drawn, in order: {id, place}.
func modifiers() -> Array[Dictionary]:
	var those: Array[Dictionary] = []
	for drawn in symbols:
		if Symbols.modifiers().has(drawn.id):
			those.append({id = drawn.id, place = drawn.place})
	return those


## Which side holds more symbols, as an arrow from the middle of the ring. It is
## nothing while all of them are where the book would have them.
func lean() -> Vector2:
	var sum := Vector2.ZERO
	for drawn in symbols:
		sum += Vector2.UP.rotated(drawn.place)
	return sum if symbols.any(func(drawn: DrawnSymbol) -> bool: return drawn.by_hand) else Vector2.ZERO


## The ink of this symbol fades.
func forget(drawn: DrawnSymbol) -> void:
	symbols.erase(drawn)
	guides.forget(drawn)
	queue_redraw()


## The ink of every sign but this one fades, so that the two don't mix.
func forget_signs(but := "") -> void:
	for drawn in symbols.duplicate():
		if Symbols.SIGNS.has(drawn.id) and drawn.id != but:
			forget(drawn)


## One of these goes back in the book, along with its ink.
func take_off(which: String) -> void:
	var gone := guides.take_off(which)
	if gone and gone.inked:
		symbols = symbols.filter(func(drawn: DrawnSymbol) -> bool:
			return drawn.id != which or absf(angle_difference(drawn.place, gone.place)) > SymbolGuides.APART / 2.0)
		queue_redraw()


## Whether there is any ink on the sheet.
func is_clean() -> bool:
	return strokes().is_empty()


## Symbols keep clear of the mark that was drawn, or of the one to copy.
func _make_room() -> void:
	var lines := _mark_strokes.duplicate()
	if mark == "":
		lines.clear()
		for line: PackedVector2Array in MarkReader.marks.get(guide, []):
			lines.append(line * Transform2D(0.0, Vector2.ONE * MARK, 0.0, Vector2.ZERO))
	guides.make_room(lines)


func touch_down(at: Vector2) -> void:
	if guides.grab(on_sheet(at)):
		hint.emit("Slide it to where you want it", "Then draw over it. Far off the ring, it goes back in the book.")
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
	if guides.carrying() and not guides.let_go():
		hint.emit("There's no room for it here", "Every place round the ring is taken.")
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
	elif _is_part_of_symbol(stroke):
		_judge()
		var drawn := _symbol_for(stroke)
		if drawn == null:
			drawn = DrawnSymbol.new()
			symbols.append(drawn)
		drawn.add(stroke)
		guides.note_ink(symbols)
		_wait = WAIT_AFTER_STROKE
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
			if mark:
				_read_symbols(false)
			elif _mark_strokes.is_empty() and not symbols.is_empty():
				hint.emit("Now the mark", "Draw it in the middle, then the ring round both.")


## Reads the symbols that have new ink. While somebody is still tracing one, it
## waits for the rest, unless `all`.
func _read_symbols(all: bool) -> void:
	for drawn in symbols.duplicate():
		if drawn.id == "" and (all or not guides.unfinished(drawn)):
			var over := guides.near(drawn.place)
			drawn.id = SymbolReader.read(drawn.strokes, mark, over.symbol if over else "")
			symbol_read.emit(drawn)


## The symbol that this stroke goes on with, if there is one.
func _symbol_for(stroke: PackedVector2Array) -> DrawnSymbol:
	var place := Vector2.UP.angle_to(Symbols.middle([stroke]))
	var over := guides.near(place)
	for n in range(symbols.size() - 1, -1, -1):
		var drawn := symbols[n]
		var apart := absf(angle_difference(drawn.place, place))
		if apart < SymbolGuides.APART / 2.0 and over and guides.near(drawn.place) == over:
			return drawn
		if apart < BESIDE and drawn.away_from(stroke) < TOGETHER:
			return drawn
	return null


## Long and far out: the ring. It can be drawn in several goes.
func _is_ring(stroke: PackedVector2Array) -> bool:
	var out := 0.0
	for point in stroke:
		out += point.length() / stroke.size()
	var turned := 0.0
	for n in range(1, stroke.size()):
		turned += stroke[n - 1].angle_to(stroke[n])
	if out < RING_FROM or absf(turned) > 1.2:
		return out > 0.7 and absf(turned) > 1.2
	if out > RING_SURELY or Symbols.extent([stroke]) > LARGEST:
		return true
	# A short piece just inside the ring closes a gap in it, or belongs to a symbol.
	return not _ring_strokes.is_empty() and _symbol_for(stroke) == null and guides.near(Vector2.UP.angle_to(Symbols.middle([stroke]))) == null


## Small, off to the side, and drawn once the mark is finished or over a guide.
func _is_part_of_symbol(stroke: PackedVector2Array) -> bool:
	var middle := Symbols.middle([stroke])
	if middle.length() < SYMBOLS_FROM or Symbols.extent([stroke]) > LARGEST:
		return false
	return mark != "" or guides.near(Vector2.UP.angle_to(middle)) != null or (not _mark_strokes.is_empty() and MarkReader.read(_mark_strokes) != "")


func _judge() -> void:
	_wait = 0.0
	if mark or _mark_strokes.is_empty():
		return
	mark = MarkReader.read(_mark_strokes)
	if mark:
		_make_room()
		mark_read.emit(mark)
		# What was drawn round it may mean something else to this element.
		for drawn in symbols:
			drawn.id = ""
		if not symbols.is_empty():
			_wait = WAIT_AFTER_STROKE
		if mark:
			_check_ring()
	else:
		forget_mark()
		hint.emit("The ink doesn't know that mark", "Copy one from the left edge. Tap it to trace it here.")


## Signs that do nothing to this mark are left out when the ring closes.
func _drop_useless_signs() -> void:
	symbols = symbols.filter(func(drawn: DrawnSymbol) -> bool:
		return Symbols.modifiers().has(drawn.id) or SpellBook.SIGNED.has(mark + "+" + drawn.id))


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
		_wait = 0.0
		_read_symbols(true)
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
		draw_mark(self, guide, size / 2.0, radius * MARK, Color(BookPrint.BLACK, 0.2), 9.0)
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
