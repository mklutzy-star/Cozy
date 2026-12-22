class_name SymbolGuides
extends Control
## The red symbols on the sheet that show where to draw. They stand upright, and can
## be anywhere on the page, inside the ring or outside it, but not on the mark, on
## the ring's line or on each other. A round grip beside each of them moves it. Off
## the page, a symbol hangs above the finger that carries it.
## Everything here is in the sheet's measure, where the ring is 1.0 from the middle.

## Something was put down or taken away.
signal changed

## The space each of them needs, from its middle, and how near two middles can be.
const HALF := 0.17
const APART := 0.38
## How much room they leave round the mark, and between which circles the ring runs.
const CLEAR := 0.05
const RING := [0.97, 1.05]
## Places to fill first: round the mark, as angles from the top in degrees. The
## corners of the page come next.
const PLACES := [0, 180, 108, -108, 72, -72, 36, -36, 144, -144]
## How far a grip is from the middle of its symbol, and the ways it can be: the
## first that has most room, in degrees from straight out.
const GRIP := 0.36
const GRIP_WAYS := [0, 45, -45, 90, -90, 135, -135, 180]
const GRIP_TOUCH := 25.0
## A carried symbol is this far above the finger, which would hide it.
const LIFT := Vector2(0, -0.3)
## Free places are looked for this far apart.
const STEP := 0.045
const PALE := 0.45


## One place on the sheet to draw a symbol.
class Guide:
	var symbol := ""
	## What it was put down as. "" if it is only here because something was drawn.
	var meant := ""
	var spot := Vector2.ZERO
	## Where it looks to be, on its way there.
	var shown := Vector2.ZERO
	## Where its grip is, from its middle.
	var grip := Vector2.ZERO
	## The player chose this place.
	var by_hand := false
	var inked := false
	## 1 when it has just been put down, then less.
	var fresh := 1.0

	func box(more := 0.0) -> Rect2:
		return Rect2(spot, Vector2.ZERO).grow(SymbolGuides.HALF + more)


## The page in this Control's own pixels. Let go outside it, a symbol goes away.
var page := Rect2()
## The one of the six signs that is on the sheet, or "".
var sign_name: String:
	get:
		for guide in _guides:
			if Symbols.SIGNS.has(guide.symbol):
				return guide.symbol
		return ""

var _guides: Array[Guide] = []
var _hand := Vector2.ZERO
var _carried: Guide
var _by_grip := false
## False when there is nowhere to put the carried one.
var _fits := true
## 0 while the carried symbol hangs above the finger, 1 when it sits in its place.
var _seated := 0.0
var _shown_open := 0.0
## Where the middle of a symbol can be.
var _room := Rect2(-0.97, -1.03, 1.94, 2.06)
var _in_the_way: Array[Rect2] = []
## The mark and a little round it.
var _hull := PackedVector2Array()
## Places clear of the mark, found when they are needed.
var _open := PackedVector2Array()
## What is being carried goes over everything else.
var _above := Control.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	show_behind_parent = true
	_above.mouse_filter = MOUSE_FILTER_IGNORE
	_above.z_index = 1
	_above.draw.connect(_draw_carried)
	add_child(_above)


## Says where symbols can be, in this Control's own pixels: on this part of the page,
## and clear of what is `in_the_way`.
func set_room(room: Rect2, in_the_way: Array[Rect2]) -> void:
	var most := Vector2.ONE * (SpellPaper.EDGE - HALF)
	var from := (_on_sheet(room.position) + Vector2.ONE * HALF).max(-most)
	_room = Rect2(from, (_on_sheet(room.end) - Vector2.ONE * HALF).min(most) - from)
	_in_the_way.clear()
	for thing in in_the_way:
		_in_the_way.append(Rect2(_on_sheet(thing.position), thing.size / _ring()))
	_open.clear()


# --- What is on the sheet ----------------------------------------------------------

## Puts another of these in the first free place. False if there is none.
func add(which: String) -> bool:
	var guide := _new_guide(which)
	var spot := _usual_spot()
	if spot == Vector2.INF:
		return false
	_put(guide, spot)
	guide.shown = spot
	return true


## Puts this one of the six signs on the sheet instead of any other, or takes it
## off. Modifiers stay.
func choose(which: String) -> void:
	if which == sign_name:
		return
	_guides = _guides.filter(func(guide: Guide) -> bool: return not Symbols.SIGNS.has(guide.symbol))
	if which:
		add(which)
	queue_redraw()


func clear() -> void:
	_guides.clear()
	queue_redraw()


## Takes one of these off the sheet, if possible one that isn't drawn yet.
func take_off(which: String) -> Guide:
	var those := _guides.filter(func(guide: Guide) -> bool: return guide.symbol == which)
	if those.is_empty():
		return null
	those.sort_custom(func(a: Guide, b: Guide) -> bool: return b.inked and not a.inked)
	_guides.erase(those[0])
	queue_redraw()
	return those[0]


## Every modifier on the sheet, drawn or not: {id, spot}.
func modifiers() -> Array[Dictionary]:
	return placed().filter(func(one: Dictionary) -> bool: return not Symbols.SIGNS.has(one.id))


## Every symbol on the sheet, drawn or not: {id, spot}.
func placed() -> Array[Dictionary]:
	var those: Array[Dictionary] = []
	for guide in _guides:
		those.append({id = guide.symbol, spot = guide.spot})
	return those


## How many are still to be drawn.
func left() -> int:
	return _guides.filter(func(guide: Guide) -> bool: return not guide.inked).size()


## How many of this symbol are on the sheet, drawn or not.
func count(which: String) -> int:
	return _guides.filter(func(guide: Guide) -> bool: return guide.symbol == which).size()


## The mark changed, so they move out of its way.
func make_room(mark: Array[PackedVector2Array]) -> void:
	_hull = around(mark, CLEAR)
	_open.clear()
	for guide in _guides:
		if not guide.inked and not _is_open(guide.spot):
			var spot := _free_spot(guide.spot, guide)
			if spot != Vector2.INF:
				_put(guide, spot)


## Notes which of them have been drawn over.
func note_ink(drawn: Array[DrawnSymbol]) -> void:
	for guide in _guides:
		var ink := 0.0
		for one in drawn:
			if one.guide == guide:
				ink += one.ink()
		guide.inked = guide.inked or ink > 0.6 * _length(guide.symbol)
	queue_redraw()


## Whether what was drawn over a red symbol is still less than all of it.
func unfinished(drawn: DrawnSymbol) -> bool:
	return drawn.guide != null and not drawn.guide.inked and drawn.ink() < 0.6 * _length(drawn.guide.symbol)


## All the ink is gone, so they show again as they were.
func forget_ink() -> void:
	for guide in _guides.duplicate():
		_unmark(guide)
	queue_redraw()


## The ink of this one is gone.
func forget(drawn: DrawnSymbol) -> void:
	if drawn.guide:
		_unmark(drawn.guide)
	if not _guides.has(drawn.guide):
		drawn.guide = null
	queue_redraw()


func _unmark(guide: Guide) -> void:
	guide.inked = false
	guide.symbol = guide.meant
	if guide.meant == "":
		_guides.erase(guide)


## A symbol was read. If it isn't what a guide showed, one of them changes to it.
func follow(drawn: DrawnSymbol) -> void:
	if drawn.guide == null or not _guides.has(drawn.guide):
		# Drawn somewhere else than its guide showed, or without one.
		drawn.guide = null
		for other in _guides:
			if other.symbol == drawn.id and not other.inked:
				drawn.guide = other
				break
		if drawn.guide == null:
			drawn.guide = Guide.new()
			drawn.guide.fresh = 0.0
			_guides.append(drawn.guide)
		drawn.guide.spot = drawn.spot
		drawn.guide.shown = drawn.spot
		drawn.guide.by_hand = true
		drawn.guide.inked = true
	drawn.guide.symbol = drawn.id
	drawn.guide.inked = drawn.guide.inked or drawn.guide.meant != drawn.id
	queue_redraw()


## The red symbol that this stroke was drawn over, if there is one. A hand that
## traces isn't exact, so it goes by where the middle of the stroke is.
func under(stroke: PackedVector2Array) -> Guide:
	var best: Guide = null
	if Symbols.extent([stroke]) < HALF * 3.0:
		var middle := Symbols.middle([stroke])
		for guide in _guides:
			if guide.box(0.05).has_point(middle) and (best == null or guide.spot.distance_to(middle) < best.spot.distance_to(middle)):
				best = guide
	return best


# --- Carrying ---------------------------------------------------------------------------

func carrying() -> bool:
	return _carried != null


## Lifts a new one off its leaf.
func lift(which: String, at: Vector2) -> void:
	_carried = _new_guide(which)
	_carried.by_hand = true
	_by_grip = false
	_seated = 0.0
	_hand = at


## Takes hold of the grip here, if there is one. A touch on a symbol itself is for
## drawing it.
func grab(at: Vector2) -> bool:
	if _guides.any(func(guide: Guide) -> bool: return not guide.inked and guide.box().has_point(at)):
		return false
	for guide in _guides:
		var away := at.distance_to(guide.shown + guide.grip)
		# On the ring's own line, the touch is for drawing the ring.
		if not guide.inked and away * _ring() < GRIP_TOUCH and away < absf(at.length() - 1.0) + 0.02:
			_guides.erase(guide)
			guide.by_hand = true
			_carried = guide
			_by_grip = true
			_seated = 1.0
			_hand = at
			return true
	return false


func carry(at: Vector2) -> void:
	_hand = at
	if _carried and _over_page():
		var spot := _free_spot(_held().clamp(_room.position, _room.end), _carried)
		_fits = spot != Vector2.INF
		if _fits:
			_carried.spot = spot
			if _seated < 0.05:
				_carried.shown = spot


## Puts the carried one down here, or away. False if there was no room for it.
func let_go() -> bool:
	if _carried == null:
		return true
	var guide := _carried
	_carried = null
	var over := _over_page_with(guide)
	if over and _fits:
		if Symbols.SIGNS.has(guide.symbol) and sign_name != guide.symbol:
			choose("")
		guide.fresh = 1.0
		_put(guide, guide.spot)
	_above.queue_redraw()
	changed.emit()
	return _fits or not over


## Where the finger holds the middle of the carried symbol.
func _held() -> Vector2:
	return _hand - _carried.grip if _by_grip else _hand + LIFT


func _over_page() -> bool:
	return _over_page_with(_carried)


func _over_page_with(guide: Guide) -> bool:
	return page.has_point(_px(_hand - guide.grip if _by_grip else _hand + LIFT))


# --- Places ---------------------------------------------------------------------------

func _new_guide(which: String) -> Guide:
	var guide := Guide.new()
	guide.symbol = which
	guide.meant = which
	return guide


func _put(guide: Guide, spot: Vector2) -> void:
	guide.spot = spot
	if not _guides.has(guide):
		_guides.append(guide)
	for other in _guides:
		other.grip = _grip_for(other)
	queue_redraw()


## Where the book puts the next one. INF if the page is full.
func _usual_spot() -> Vector2:
	var wanted: Array = PLACES.map(func(turn: int) -> Vector2: return Vector2.UP.rotated(deg_to_rad(turn)) * Symbols.OUT)
	wanted += [_room.position + Vector2(_room.size.x, 0), _room.position, _room.end, _room.position + Vector2(0, _room.size.y)]
	for spot: Vector2 in wanted:
		if _is_open(spot) and _is_free(spot):
			return spot
	return _free_spot(Vector2.UP * Symbols.OUT)


## This place, or the nearest to it that is clear of the mark and of the others. INF
## if there is none.
func _free_spot(wanted: Vector2, but: Guide = null) -> Vector2:
	if _is_open(wanted) and _is_free(wanted, but):
		return wanted
	if _open.is_empty():
		_find_open()
	var best := Vector2.INF
	var least := INF
	for spot in _open:
		var away := spot.distance_squared_to(wanted)
		if away < least and _is_free(spot, but):
			least = away
			best = spot
	return best


func _find_open() -> void:
	for down in floori(_room.size.y / STEP) + 1:
		for across in floori(_room.size.x / STEP) + 1:
			var spot := _room.position + Vector2(across, down) * STEP
			if _is_open(spot):
				_open.append(spot)


## On the page, and clear of the mark and of the ring's line.
func _is_open(spot: Vector2) -> bool:
	var box := Rect2(spot, Vector2.ZERO).grow(HALF * 0.9)
	if not _room.grow(0.001).has_point(spot) or _in_the_way.any(func(thing: Rect2) -> bool: return thing.intersects(box)):
		return false
	var least := INF
	var most := 0.0
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(0.8, 0.8), Vector2(-0.8, 0.8)]:
		var edge := spot + way * HALF
		if Geometry2D.is_point_in_polygon(edge, _hull):
			return false
		least = minf(least, edge.length())
		most = maxf(most, edge.length())
	if most > RING[0] and least < RING[1]:
		return false
	for corner in _hull:
		if box.has_point(corner):
			return false
	return true


## Clear of the other symbols.
func _is_free(spot: Vector2, but: Guide = null) -> bool:
	for guide in _guides:
		if guide != but and guide.spot.distance_squared_to(spot) < APART * APART:
			return false
	return true


## Which side of a symbol its grip goes on: outwards, unless something is there.
func _grip_for(guide: Guide) -> Vector2:
	var out := guide.spot.normalized() if guide.spot.length() > 0.1 else Vector2.UP
	var best := out * GRIP
	if not page.has_area():
		return best
	var least := INF
	for turn: float in GRIP_WAYS:
		var at := guide.spot + out.rotated(deg_to_rad(turn)) * GRIP
		var crowd := 0.0 if page.grow(-16.0).has_point(_px(at)) else 9.0
		crowd += 3.0 * float(absf(at.length() - 1.0) < 0.06) + 2.0 * float(Geometry2D.is_point_in_polygon(at, _hull))
		crowd += 9.0 * float(_in_the_way.any(func(thing: Rect2) -> bool: return thing.grow(0.05).has_point(at)))
		for other in _guides:
			if other != guide:
				crowd += 3.0 * float(other.box(GRIP_TOUCH / _ring()).has_point(at)) + float(at.distance_to(other.spot + other.grip) < 0.16)
		if crowd < least:
			least = crowd
			best = at - guide.spot
	return best


## The outline of these lines and of this much round them.
static func around(lines: Array[PackedVector2Array], more: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for line in lines:
		points.append_array(line)
	if points.size() < 2:
		return PackedVector2Array()
	var hull := Geometry2D.convex_hull(points)
	hull.resize(maxi(hull.size() - 1, 0))
	var grown := Geometry2D.offset_polygon(hull, more, Geometry2D.JOIN_ROUND) if hull.size() > 2 else []
	if grown.is_empty():
		grown = Geometry2D.offset_polyline(points, more, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)
	return grown[0] if grown else PackedVector2Array()


static func _length(which: String) -> float:
	return DrawnSymbol.length(Symbols.strokes(which), 1.0) * Symbols.UNIT


# --- Drawing ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	var soft := 1.0 - exp(-18.0 * delta)
	var going := false
	for guide in _guides:
		going = going or guide.fresh > 0.0 or not guide.shown.is_equal_approx(guide.spot)
		guide.shown = guide.shown.lerp(guide.spot, soft)
		guide.fresh = move_toward(guide.fresh, 0.0, delta / 0.8)
	if _carried:
		# It goes along with the finger, and slides round whatever is in its way.
		_carried.shown = _carried.shown.lerp(_carried.spot, 1.0 - exp(-45.0 * delta))
		_seated = lerpf(_seated, 1.0 if _over_page() and _fits else 0.0, soft)
		_above.queue_redraw()
	var shown_open := move_toward(_shown_open, 1.0 if _carried else 0.0, delta * 6.0)
	if going or shown_open != _shown_open:
		_shown_open = shown_open
		queue_redraw()


func _px(point: Vector2) -> Vector2:
	return (point / SpellPaper.EDGE + Vector2.ONE) * size / 2.0


func _on_sheet(at: Vector2) -> Vector2:
	return (at / size * 2.0 - Vector2.ONE) * SpellPaper.EDGE


func _ring() -> float:
	return size.x / 2.0 / SpellPaper.EDGE


func _draw() -> void:
	if _shown_open > 0.0:
		_draw_open()
	for guide in _guides:
		if guide.inked:
			continue
		# It comes down like a stamp, and shakes a little to show that it can be moved.
		var shake := Vector2(0.05 * guide.fresh * sin((1.0 - guide.fresh) * 15.0), 0)
		_draw_symbol(self, guide.symbol, _px(guide.shown + shake), 1.0 + 0.3 * maxf(guide.fresh * 3.0 - 2.0, 0.0), Color(BookPrint.RED, lerpf(PALE, 0.95, guide.fresh)))
		_draw_grip(self, guide.shown + shake + guide.grip)


## Dots wherever a symbol can go.
func _draw_open() -> void:
	if _open.is_empty():
		_find_open()
	var color := Color(BookPrint.RED, 0.42 * _shown_open)
	for spot in _open:
		var step := ((spot - _room.position) / STEP).round()
		if int(step.x) % 3 == 0 and int(step.y) % 3 == 0 and _is_free(spot):
			draw_rect(Rect2(_px(spot) - Vector2(2, 2), Vector2(4, 4)), color)


func _draw_carried() -> void:
	if _carried == null:
		return
	var eased := smoothstep(0.0, 1.0, _seated)
	var at := _px(_held().lerp(_carried.shown, eased))
	if eased < 0.98:
		_draw_symbol(_above, _carried.symbol, at + Vector2(5, 8), 1.12, Color(BookPrint.BLACK, 0.2 * (1.0 - eased)))
	_draw_symbol(_above, _carried.symbol, at, lerpf(1.12, 1.0, eased), BookPrint.RED)
	if _by_grip:
		_draw_grip(_above, _on_sheet(at) + _carried.grip)


func _draw_symbol(on: Control, which: String, at: Vector2, large: float, color: Color) -> void:
	BookPrint.strokes(on, Symbols.strokes(which), Transform2D(0.0, at), Symbols.UNIT * _ring() * large, color, 7.0 * large)


## A small round grip with an arrow each way.
func _draw_grip(on: Control, spot: Vector2) -> void:
	var at := _px(spot)
	on.draw_circle(at, 14.0, Color("f4ead0"), true, -1.0, true)
	on.draw_arc(at, 13.0, 0, TAU, 32, BookPrint.RED, 2.0, true)
	for n in 4:
		var turn := TAU * n / 4.0
		on.draw_colored_polygon([at + Vector2(10.0, 0).rotated(turn), at + Vector2(4.5, -4.5).rotated(turn), at + Vector2(4.5, 4.5).rotated(turn)], BookPrint.RED)
