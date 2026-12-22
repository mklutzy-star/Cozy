class_name SpellMaker
extends TouchZone
## Puts a page together with taps, for testing. An element gets one more with each tap,
## and its minus takes one away. The small page shows where the next symbol goes: tap
## another side of it, inside or outside the ring, and then tap symbols.

## The page is finished: {id, at} for everything on it, as BookPages.Page has it.
signal made(marks: Array[Dictionary])

const SIZE := Vector2(970, 340)
const ELEMENT := Vector2(78, 116)
const SYMBOL := Vector2(76, 76)
## Where the symbols begin, and the page.
const SYMBOLS := 344.0
const PAGE := Rect2(732, 0, 238, 238)
const GAP := 6.0
const MINUS := 34.0
## How far out symbols go, in rings, and how much of a side they can share, in radians.
const INSIDE := 0.74
const OUTSIDE := 1.3
const SHARE := 0.7

var _counts: Dictionary[String, int] = {}
## Each symbol on the page: [id, side clockwise from the top, whether it is outside].
var _symbols: Array[Array] = []
var _way := 0
var _outside := false
var _clear := DebugTab.new("Clear")
var _give := DebugTab.new("Give me the page")


func _init() -> void:
	super()
	size = SIZE
	_give.position = Vector2(SIZE.x - _give.size.x, SIZE.y - _give.size.y)
	_clear.position = _give.position - Vector2(_clear.size.x + 10.0, 0)
	_clear.tapped.connect(_on_clear)
	_give.tapped.connect(func() -> void:
		if not _counts.is_empty():
			made.emit(marks()))
	add_child(_clear)
	add_child(_give)


## Everything on the page: {id, at}. Elements sit as the book seats them, and symbols of
## one side share it out.
func marks() -> Array[Dictionary]:
	var those: Array[Dictionary] = []
	var elements: Array[String] = []
	for id in _counts:
		for n in _counts[id]:
			elements.append(id)
	var seats: Array = PageSheet.seats(elements.size()).spots
	for n in elements.size():
		those.append({id = elements[n], at = seats[n]})
	for way in 8:
		for outside: bool in [false, true]:
			var here := _symbols.filter(func(one: Array) -> bool: return one[1] == way and one[2] == outside)
			var out := OUTSIDE if outside else INSIDE
			var step := minf(PageSheet.APART / out, SHARE / maxi(here.size(), 1))
			for n in here.size():
				those.append({id = here[n][0], at = Vector2.UP.rotated(way * PI / 4.0 + (n - (here.size() - 1) / 2.0) * step) * out})
	return those


func _on_clear() -> void:
	_counts.clear()
	_symbols.clear()
	queue_redraw()


func touch_down(at: Vector2) -> void:
	at -= global_position
	var elements := PageMarks.elements()
	for n in elements.size():
		if _element_at(n).has_point(at):
			_count(elements[n], -1 if (at - _element_at(n).position).x < MINUS and (at - _element_at(n).position).y < MINUS else 1)
	var symbols := PageMarks.symbols()
	for n in symbols.size():
		if _symbol_at(n).has_point(at) and _symbols.size() < PagePlan.MOST_SYMBOLS:
			_symbols.append([symbols[n], _way, _outside])
	if PAGE.has_point(at):
		_choose((at - PAGE.get_center()) / _ring())
	queue_redraw()


func _count(id: String, by: int) -> void:
	var there: int = _counts.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0)
	if by > 0 and there >= PagePlan.MOST_ELEMENTS:
		return
	_counts[id] = maxi(_counts.get(id, 0) + by, 0)
	if _counts[id] == 0:
		_counts.erase(id)


## A symbol that is tapped goes away. Anywhere else is where the next one goes.
func _choose(at: Vector2) -> void:
	for mark in marks():
		if not PageMarks.is_element(mark.id) and mark.at.distance_to(at) < PageSheet.HALF:
			var way := wrapi(roundi(atan2(mark.at.x, -mark.at.y) / (PI / 4.0)), 0, 8)
			_symbols.erase([mark.id, way, mark.at.length() > PagePlan.RING])
			return
	_way = wrapi(roundi(atan2(at.x, -at.y) / (PI / 4.0)), 0, 8)
	_outside = at.length() > PagePlan.RING


## Pixels from the middle of the page to its ring.
static func _ring() -> float:
	return PAGE.size.x / 2.0 / PagePlan.EDGE


static func _element_at(n: int) -> Rect2:
	@warning_ignore("integer_division")
	return Rect2(Vector2(n % 4, n / 4) * (ELEMENT + Vector2.ONE * GAP), ELEMENT)


static func _symbol_at(n: int) -> Rect2:
	@warning_ignore("integer_division")
	return Rect2(Vector2(SYMBOLS, 0) + Vector2(n % 5, n / 5) * (SYMBOL + Vector2(0, GAP)), SYMBOL)


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(9)
	var elements := PageMarks.elements()
	for n in elements.size():
		var id: String = elements[n]
		var spot := _element_at(n)
		var much: int = _counts.get(id, 0)
		box.bg_color = Color(Hud.CREAM, 0.3 if much else 0.12)
		draw_style_box(box, spot)
		_draw_mark(id, spot.position + Vector2(ELEMENT.x / 2.0, 50), 22.0, PageMarks.color(id, "pale"), 3.0)
		Hud.label(self, PageMarks.facts(id).name + (" ×%d" % much if much else ""), spot.position + Vector2(0, 98), ELEMENT.x, 16, Hud.CREAM)
		if much:
			draw_line(spot.position + Vector2(9, 16), spot.position + Vector2(23, 16), Hud.CREAM, 3.0)
	var symbols := PageMarks.symbols()
	for n in symbols.size():
		var spot := _symbol_at(n)
		box.bg_color = Color(Hud.CREAM, 0.12)
		draw_style_box(box, spot.grow_side(SIDE_RIGHT, -GAP))
		_draw_mark(symbols[n], spot.position + Vector2((SYMBOL.x - GAP) / 2.0, 30), 15.0, Hud.CREAM, 2.5)
		Hud.label(self, PageMarks.facts(symbols[n]).name, spot.position + Vector2(0, 63), SYMBOL.x - GAP, 14, Hud.CREAM)
	_draw_page()
	var plan := PagePlan.read(marks())
	draw_multiline_string(Hud.font(), Vector2(0, PAGE.size.y + 32), plan.words() + " " + " ".join(plan.lines(3)) if _counts else "Tap elements, then tap a side of the page and the symbols that go there.",
		HORIZONTAL_ALIGNMENT_LEFT, _clear.position.x - 20.0, 16, 4, Hud.CREAM)


func _draw_page() -> void:
	var middle := PAGE.get_center()
	draw_rect(PAGE, PageInk.PAPER)
	# Where the next symbol goes.
	var from := PagePlan.RING if _outside else PagePlan.MIDDLE
	var to := PagePlan.EDGE if _outside else PagePlan.RING
	var piece := PackedVector2Array()
	for n in 9:
		piece.append(middle + (Vector2.UP.rotated((_way - 0.5 + n / 8.0) * PI / 4.0) * from) * _ring())
	for n in range(8, -1, -1):
		piece.append(middle + (Vector2.UP.rotated((_way - 0.5 + n / 8.0) * PI / 4.0) * to).clampf(-PagePlan.EDGE, PagePlan.EDGE) * _ring())
	draw_colored_polygon(piece, Color(PageCaster.GOLD, 0.9))
	draw_arc(middle, _ring(), 0, TAU, 48, Hud.INK, 2.0)
	var half: float = PageSheet.seats(_counts.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0)).half
	for mark in marks():
		var is_element := PageMarks.is_element(mark.id)
		_draw_mark(mark.id, middle + mark.at * _ring(), (half if is_element else PageSheet.SYMBOL) * _ring(), Hud.INK if is_element else BookPrint.RED, 2.0)


func _draw_mark(id: String, at: Vector2, half: float, color: Color, wide: float) -> void:
	for stroke in PageMarks.strokes(id):
		draw_polyline(Transform2D(0.0, Vector2.ONE * half, 0.0, at) * stroke, color, wide)
