class_name SpellPaper
extends TouchZone
## The part of the book's right page that the player draws on: a mark in the
## middle, a ring round it, and symbols wherever there is room. Lines come one at
## a time and in any order, so each is sorted by where it is and what it goes with.

signal mark_read(spell: String)
signal ring_closed
signal symbol_read(drawn: DrawnSymbol)
signal hint(title: String, body: String)

## The guide ring sits at 1.0; the sheet's edge is at 1.2.
const EDGE := 1.2
## How large the mark to copy is, beside the ring.
const MARK := 0.5
## Lines larger than this belong to the mark or the ring.
const LARGEST := 0.5
## Lines this near to each other make one symbol, if it stays small enough.
const TOGETHER := 0.17
## How far from the middle a small line can still begin a mark.
const MIDDLE := 0.52
## A mark is well drawn if it is no more unlike its shape than this.
const WELL := 2.2
## A line that goes this far round the mark is the ring, at any size, as long as it is
## this round. A mark can have a circle of its own, but it isn't this far out.
const NEARLY_ROUND := 0.7
const ROUND := 0.62
const FURTHER_OUT := 0.62
## A shorter line is a piece of the ring if this much of it goes round the middle. One
## that goes further round than this bends enough to show what it goes round.
const GOES_ROUND := 0.75
const BENDS := 1.0
## The ring is seen as this many parts. It is closed when only these few are missing.
const BINS := 72
const GAP := 3
## How long after the last line the ink is read, and after one was taken back.
const WAIT := 0.75
const LONGER := 1.3
## The quill's line, at its thinnest and thickest, and the slant of its nib.
const THIN := 7.0
const THICK := 15.0
const NIB := 0.75
## The ink of a symbol that does nothing.
const PALE := Color("a59f94")

## The mark on the sheet, or "" while it isn't one.
var mark := ""
## A faint mark to copy.
var guide := "": set = _set_guide
## The element whose tab the player tapped. What is drawn is likelier to be this one.
var meant := ""
## The symbols to copy, wherever the player put them.
var guides := SymbolGuides.new()
## The symbols that have been drawn, in order.
var symbols: Array[DrawnSymbol] = []
var pen := Vector2.ZERO

var _mark_strokes: Array[PackedVector2Array] = []
## What those are read as. null once they have changed.
var _so_far: MarkReader.Found
## How many of those have been read already.
var _read := 0
var _ring_strokes: Array[PackedVector2Array] = []
## The list that each line went to, in the order they were drawn.
var _order: Array[Array] = []
var _live := PackedVector2Array()
var _drawing := false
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
	symbols.clear()
	_ring_strokes.clear()
	_order.clear()
	_live = PackedVector2Array()
	_drawing = false
	_wait = 0.0
	guides.forget_ink()
	forget_mark()


## Takes back the last line. False if there is nothing on the sheet.
func undo() -> bool:
	if _order.is_empty():
		return false
	var those: Array = _order.pop_back()
	those.pop_back()
	_wait = LONGER
	if is_same(those, _mark_strokes):
		mark = ""
		_read = 0
		_so_far = null
		_make_room()
	for drawn in symbols.duplicate():
		if is_same(those, drawn.strokes):
			drawn.unread()
			guides.forget(drawn)
			if those.is_empty():
				symbols.erase(drawn)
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
	return best


## Every modifier that was drawn, in order: {id, spot}.
func modifiers() -> Array[Dictionary]:
	var those: Array[Dictionary] = []
	for drawn in symbols:
		if Symbols.modifiers().has(drawn.id):
			those.append({id = drawn.id, spot = drawn.spot})
	return those


## Which side holds more symbols, as an arrow from the middle of the ring. It is
## nothing while all of them are where the book put them.
func lean() -> Vector2:
	var sum := Vector2.ZERO
	for drawn in symbols:
		sum += drawn.spot / Symbols.OUT
	return sum if symbols.any(func(drawn: DrawnSymbol) -> bool: return drawn.guide and drawn.guide.by_hand) else Vector2.ZERO


## Whether there is any ink on the sheet.
func is_clean() -> bool:
	return _order.is_empty()


# --- Ink that goes again ------------------------------------------------------------

## The ink of this symbol fades.
func forget(drawn: DrawnSymbol) -> void:
	symbols.erase(drawn)
	guides.forget(drawn)
	_forget_order(drawn.strokes)
	queue_redraw()


## The ink of every sign but this one fades, so that the two don't mix.
func forget_signs(but := "") -> void:
	for drawn in symbols.duplicate():
		if Symbols.SIGNS.has(drawn.id) and drawn.id != but:
			forget(drawn)


## One of these goes back in the book, along with its ink.
func take_off(which: String) -> void:
	var gone := guides.take_off(which)
	for drawn in symbols.duplicate():
		if gone and drawn.guide == gone:
			forget(drawn)


func forget_mark() -> void:
	mark = ""
	_read = 0
	_so_far = null
	_mark_strokes.clear()
	_forget_order(_mark_strokes)
	_make_room()
	queue_redraw()


func _forget_ring() -> void:
	_ring_strokes.clear()
	_forget_order(_ring_strokes)
	queue_redraw()


func _forget_order(those: Array) -> void:
	_order = _order.filter(func(other: Array) -> bool: return not is_same(other, those))


# --- Touch -------------------------------------------------------------------------

func touch_down(at: Vector2) -> void:
	if guides.grab(on_sheet(at)):
		hint.emit("Slide it to where you want it", "Then draw over it. Slid off the page, it goes back in the book.")
		return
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
		hint.emit("There's no room for it here", "Every place on the page is taken.")
	if not _drawing:
		return
	_drawing = false
	var stroke := _live
	_live = PackedVector2Array()
	_sort(stroke)
	queue_redraw()


func _process(delta: float) -> void:
	if _wait > 0.0 and not _drawing:
		_wait -= delta
		if _wait <= 0.0:
			if _judge():
				_wait = WAIT if not symbols.is_empty() else 0.0
			elif mark:
				_read_symbols()
			elif _mark_strokes.is_empty() and not symbols.is_empty():
				hint.emit("Now the mark", "Draw it in the middle, then the ring round it.")


# --- What a line belongs to -----------------------------------------------------------

func _sort(stroke: PackedVector2Array) -> void:
	var over := guides.under(stroke)
	_wait = WAIT
	if over == null and _is_ring(stroke):
		_ring_strokes.append(stroke)
		_order.append(_ring_strokes)
		_check_ring()
	elif over == null and _is_mark(stroke):
		_mark_strokes.append(stroke)
		_order.append(_mark_strokes)
		_so_far = null
		if not _ring_strokes.is_empty():
			_check_ring()
	else:
		var drawn := _symbol_for(stroke, over)
		if drawn == null:
			drawn = DrawnSymbol.new()
			symbols.append(drawn)
		if over and drawn.guide == null:
			drawn.guide = over
		drawn.add(stroke)
		_order.append(drawn.strokes)
		guides.note_ink(symbols)


## The symbol that this line goes on with, if there is one.
func _symbol_for(stroke: PackedVector2Array, over: SymbolGuides.Guide) -> DrawnSymbol:
	var best: DrawnSymbol = null
	var least := TOGETHER
	for drawn in symbols:
		if over and drawn.guide == over:
			return drawn
		var away := DrawnSymbol.between(drawn.strokes, stroke)
		if (over == null or drawn.guide == null) and away < least and Symbols.extent(_and(drawn.strokes, stroke)) < LARGEST:
			least = away
			best = drawn
	# Beside one that was finished a while ago, it is the start of the next.
	if best and best.id and not Symbols.box(best.strokes).grow(0.03).has_point(Symbols.middle([stroke])) and SymbolReader.look(_and(best.strokes, stroke), mark)[1] > best.gap + 0.6:
		return null
	return best


## Round the mark, or a piece of the way round. The ring can be drawn in several goes.
func _is_ring(stroke: PackedVector2Array) -> bool:
	var middle := _middle()
	var turned := absf(_turned(stroke, middle))
	var far := _far(stroke, middle)
	if turned > NEARLY_ROUND * TAU:
		if _spread(stroke, Symbols.middle([stroke])) < ROUND:
			return false
		if far > FURTHER_OUT:
			return _mark_strokes.is_empty() or _holds_mark(stroke)
		return not _mark_strokes.is_empty() and _holds_mark(stroke) and _found().whole
	var long := DrawnSymbol.length([stroke], 0.0)
	var goes_round := far * turned > GOES_ROUND * long and _spread(stroke, middle) > ROUND
	if turned > BENDS:
		var inmost := _bends_round(stroke)
		goes_round = inmost.distance_to(middle) < 0.4 and _spread(stroke, inmost) > GOES_ROUND
	if goes_round and (long > 0.4 and far > 0.92 or long > LARGEST and far > 0.8 or turned > 0.2 * TAU and far > _reach()):
		return true
	# A piece can go on from the end of another, just as far out.
	return not _ring_strokes.is_empty() and (goes_round or long < 0.2) and DrawnSymbol.between(_ring_strokes, stroke) < 0.15 \
		and _missing(_ring_strokes) > _missing(_and(_ring_strokes, stroke)) and absf(far - _ring_near(stroke, middle)) < 0.12


## Whether this line belongs to the mark, or to a symbol beside it.
func _is_mark(stroke: PackedVector2Array) -> bool:
	var large := Symbols.extent([stroke]) > LARGEST
	var central := Symbols.middle([stroke]).length() < MIDDLE
	if mark == "" and guide and MarkReader.along(stroke, _faint()) > 0.6:
		return true
	if _mark_strokes.is_empty():
		return large or central
	var before := _found()
	var inside := _inside(stroke, SymbolGuides.around(_mark_strokes, SymbolGuides.CLEAR)) > 0.4
	if inside and large:
		return true
	if not before.whole:
		# There is more to come of this mark.
		if large or central or inside:
			return true
		return DrawnSymbol.between(_mark_strokes, stroke) < TOGETHER and MarkReader.look(_and(_mark_strokes, stroke), meant).gap < before.gap
	if inside:
		return MarkReader.look(_and(_mark_strokes, stroke), meant).gap < before.gap + 1.0
	# Beside a finished mark, a line has to make it better, or start a new one.
	return large and (MarkReader.look(_and(_mark_strokes, stroke), meant).gap < before.gap + 0.2 or MarkReader.look([stroke], meant).whole)


## What the lines of the mark are read as.
func _found() -> MarkReader.Found:
	if _so_far == null:
		_so_far = MarkReader.look(_mark_strokes, meant)
	return _so_far


static func _and(lines: Array[PackedVector2Array], stroke: PackedVector2Array) -> Array[PackedVector2Array]:
	var all := lines.duplicate()
	all.append(stroke)
	return all


## The middle of the mark, or of the sheet while there is none.
func _middle() -> Vector2:
	return Symbols.middle(_mark_strokes) if _mark_strokes else Vector2.ZERO


## The middle of the circle that a bent line is a piece of.
static func _bends_round(stroke: PackedVector2Array) -> Vector2:
	var a := stroke[0]
	var c := stroke[-1]
	var b := a
	for point in stroke:
		if absf((point - a).cross(c - a)) > absf((b - a).cross(c - a)):
			b = point
	var twice := 2.0 * (b - a).cross(c - a)
	if absf(twice) < 0.0001:
		return Vector2.INF
	var up := (c - a) * (b - a).length_squared() - (b - a) * (c - a).length_squared()
	return a + up.orthogonal() / twice


## How far a line goes round this place, in radians.
static func _turned(stroke: PackedVector2Array, middle: Vector2) -> float:
	var sum := 0.0
	for n in range(1, stroke.size()):
		sum += (stroke[n - 1] - middle).angle_to(stroke[n] - middle)
	return sum


static func _far(stroke: PackedVector2Array, middle: Vector2) -> float:
	var sum := 0.0
	for point in stroke:
		sum += point.distance_to(middle) / stroke.size()
	return sum


## The nearest a line comes to this place, as a share of the furthest.
static func _spread(stroke: PackedVector2Array, middle: Vector2) -> float:
	var least := INF
	var most := 0.001
	for point in stroke:
		least = minf(least, point.distance_to(middle))
		most = maxf(most, point.distance_to(middle))
	return least / most


## How far out the ring is where it comes nearest to this line.
func _ring_near(stroke: PackedVector2Array, middle: Vector2) -> float:
	var least := INF
	var far := 0.0
	for line in _ring_strokes:
		for point in line:
			for other: Vector2 in [stroke[0], stroke[-1]]:
				if point.distance_squared_to(other) < least:
					least = point.distance_squared_to(other)
					far = point.distance_to(middle)
	return far


static func _inside(stroke: PackedVector2Array, hull: PackedVector2Array) -> float:
	var count := 0
	for point in stroke:
		count += int(Geometry2D.is_point_in_polygon(point, hull))
	return float(count) / stroke.size()


func _holds_mark(stroke: PackedVector2Array) -> bool:
	var ink := PackedVector2Array()
	for line in _mark_strokes:
		ink.append_array(line)
	return _inside(ink, stroke) > 0.6


## How far a finished mark reaches from its middle. INF while it isn't finished.
func _reach() -> float:
	if _mark_strokes.is_empty() or not _found().whole:
		return INF
	var most := 0.0
	for line in _mark_strokes:
		for point in line:
			most = maxf(most, point.distance_to(_middle()))
	return most


# --- Reading ------------------------------------------------------------------------------

## Reads the mark. A pause doesn't end it: more lines can change it, or start it over.
## True if it is another one now. `all` if nothing more will come.
func _judge(all := false) -> bool:
	if _mark_strokes.is_empty() or _read == _mark_strokes.size() and (mark or not all):
		return false
	var found := _found()
	if _read > 0 and _read < _mark_strokes.size() and (found.gap > WELL or not found.whole):
		var newer := MarkReader.look(_mark_strokes.slice(_read), meant)
		if newer.whole and newer.gap < found.gap - 0.4:
			# The new lines make a mark by themselves, so the old ones go.
			for n in _read:
				_mark_strokes.pop_front()
				_order.remove_at(_order.find_custom(func(those: Array) -> bool: return is_same(those, _mark_strokes)))
			_so_far = newer
			found = newer
	_read = _mark_strokes.size()
	var was := mark
	mark = found.id
	_make_room()
	queue_redraw()
	if mark == "" and not all:
		if found.gap < MarkReader.TOO_FAR:
			hint.emit("Go on drawing", "This isn't a whole mark yet.")
		else:
			hint.emit("The ink doesn't know that mark", "Go on, or tap Undo. Tap a mark on the left edge to trace it here.")
	if mark == was or mark == "":
		return false
	# What was drawn round it may mean something else to this element.
	for drawn in symbols:
		drawn.unread()
	mark_read.emit(mark)
	return true


## The player taps this element's tab. If the mark can be that, it is; if not, its
## ink fades.
func read_as(id: String) -> void:
	meant = id
	guide = id
	if id == "" or mark == id or _mark_strokes.is_empty():
		return
	_so_far = null
	var found := _found()
	if found.id == id:
		mark = id
		_read = _mark_strokes.size()
		for drawn in symbols:
			drawn.unread()
		_wait = WAIT
		_make_room()
	elif MarkReader.GROWS.get(found.id) != id and (found.id or found.gap >= MarkReader.TOO_FAR):
		forget_mark()
	queue_redraw()


## Reads the symbols that have new ink. While somebody is still tracing one, it
## waits for the rest, unless `all`.
func _read_symbols(all := false) -> void:
	for drawn in symbols.duplicate():
		if drawn.id == "" and (all or not guides.unfinished(drawn)):
			var found := SymbolReader.look(drawn.strokes, mark, drawn.guide.symbol if drawn.guide else "")
			drawn.id = found[0]
			drawn.gap = found[1]
			symbol_read.emit(drawn)
	queue_redraw()


## The mark to trace, as large as it shows on the sheet.
func _faint() -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	for line: PackedVector2Array in MarkReader.marks.get(guide, []):
		lines.append(line * Transform2D(0.0, Vector2.ONE * MARK, 0.0, Vector2.ZERO))
	return lines


## Symbols keep clear of the mark that was drawn, and of the one to copy.
func _make_room() -> void:
	var lines := _mark_strokes.duplicate()
	if mark != guide:
		lines.append_array(_faint())
	guides.make_room(lines)


# --- The ring --------------------------------------------------------------------------

func _check_ring() -> void:
	if _missing(_ring_strokes) > GAP:
		hint.emit("Keep going round", "You can lift your finger and carry on.")
		return
	_judge(true)
	if mark:
		_wait = 0.0
		_read_symbols(true)
		for drawn in symbols.duplicate():
			if not drawn.works:
				forget(drawn)
		ring_closed.emit()
		return
	_forget_ring()
	if _mark_strokes.is_empty():
		hint.emit("The ring closed on nothing", "Draw a mark in the middle first.")
	else:
		forget_mark()
		hint.emit("The ink doesn't know that mark", "Tap one on the left edge to trace it here.")


## How many parts of the way round these lines leave open.
func _missing(lines: Array[PackedVector2Array]) -> int:
	var middle := _middle()
	var seen: Dictionary[int, bool] = {}
	for stroke in lines:
		for n in stroke.size():
			var from := stroke[maxi(n - 1, 0)] - middle
			var to := stroke[n] - middle
			var steps := maxi(ceili(from.distance_to(to) / 0.03), 1)
			for k in steps + 1:
				seen[int(fposmod(from.lerp(to, float(k) / steps).angle(), TAU) / TAU * BINS) % BINS] = true
	return BINS - seen.size()


# --- Drawing ----------------------------------------------------------------------------

## A place on the screen in the sheet's own measure.
func on_sheet(at: Vector2) -> Vector2:
	return ((at - global_position) / size * 2.0 - Vector2.ONE) * EDGE


func _to_screen(point: Vector2) -> Vector2:
	return (point / EDGE + Vector2.ONE) * size / 2.0


func _draw() -> void:
	var radius := size.x / 2.0 / EDGE
	for n in 60:
		draw_arc(size / 2.0, radius, TAU * n / 60, TAU * (n + 0.5) / 60, 3, Color(BookPrint.BLACK, 0.4), 3.0)
	if guide and mark != guide:
		draw_mark(self, guide, size / 2.0, radius * MARK, Color(BookPrint.BLACK, 0.2), 9.0)
	for drawn in symbols:
		for stroke in drawn.strokes:
			_ink(stroke, Hud.INK if drawn.works else PALE)
	for stroke: PackedVector2Array in _mark_strokes + _ring_strokes + [_live]:
		_ink(stroke, Hud.INK)


## The ink runs a little smoother than the finger did, without rounding off the
## corners. A round spot at every joint keeps tight turns from growing thorns.
func _ink(stroke: PackedVector2Array, color: Color) -> void:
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
			draw_line(from, to, color, minf(wide, next), true)
			wide = next
		draw_circle(to, wide / 2.0, color, true, -1.0, true)
		from = to


static func draw_mark(on: CanvasItem, id: String, middle: Vector2, reach: float, color: Color, width: float) -> void:
	for stroke: PackedVector2Array in MarkReader.marks[id]:
		var line := PackedVector2Array()
		for point in stroke:
			line.append(middle + point * reach)
		on.draw_polyline(line, color, width, true)
