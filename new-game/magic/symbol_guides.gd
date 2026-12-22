class_name SymbolGuides
extends Control
## The red symbols on the sheet that show where to draw. They sit between the mark
## and the ring and turn to face out from the middle. A knob beside each slides
## it round. Off the page, a symbol hangs above the finger that carries it.
## Everything here is in the sheet's measure, where the ring is 1.0 from the middle.

## Something was put down or taken away.
signal changed

## As many as make a spell stronger. Two pairs are all that fit.
const MOST := 4
const MOST_PAIRS := 2
## How far out their middles are.
const OUT := 0.75
## How far round the ring from each other they have to be.
const APART := 0.78
## A mark that reaches further out than this is in the way.
const ROOM := 0.57
## The knob is this far round from its symbol, and this large to a finger.
const KNOB := 0.44
const KNOB_TOUCH := 27.0
## A carried symbol is this far above the finger, which would hide it.
const LIFT := Vector2(0, -0.3)
const BINS := 72
const PALE := 0.45


## One place on the sheet to draw the symbol, as an angle from the top.
class Guide:
	var place := 0.0
	## Where it looks to be, on its way there.
	var shown := 0.0
	## Which way round the knob is.
	var side := 1.0
	## The player chose this place. Otherwise it goes where the element has room.
	var by_hand := false
	var inked := false
	## 1 when it has just been put down, then less.
	var fresh := 1.0


var sign_name := ""
## The page in this Control's own pixels. Let go outside it, a symbol goes away.
var page := Rect2()

var _guides: Array[Guide] = []
var _element := ""
var _hand := Vector2.ZERO
var _carried: Guide
var _carried_sign := ""
var _by_knob := false
## 0 while the carried symbol hangs above the finger, 1 when it sits in its place.
var _seated := 0.0
var _band := 0.0
## How far out the mark reaches each way.
var _reach := PackedFloat32Array()
## What is being carried goes over everything else.
var _above := Control.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	show_behind_parent = true
	_reach.resize(BINS)
	_above.mouse_filter = MOUSE_FILTER_IGNORE
	_above.z_index = 1
	_above.draw.connect(_draw_carried)
	add_child(_above)


# --- What is on the sheet ----------------------------------------------------------

## Puts one of these in its usual place, or takes them all away.
func choose(which: String) -> void:
	if which == sign_name:
		return
	sign_name = which
	_guides.clear()
	if which:
		_add(_free_place(SignReader.usual_place(which, _element), null))
	queue_redraw()


## How many are still to be drawn.
func left() -> int:
	return _guides.filter(func(guide: Guide) -> bool: return not guide.inked).size()


func count() -> int:
	return _guides.size()


func is_full() -> bool:
	return _guides.size() >= (MOST_PAIRS if sign_name in SignReader.ON_BOTH_SIDES else MOST)


## The mark changed, so they move out of its way.
func make_room(mark: Array[PackedVector2Array], element: String) -> void:
	_element = element
	_reach.fill(0.0)
	for stroke in mark:
		for n in range(1, stroke.size()):
			var steps := maxi(ceili(stroke[n - 1].distance_to(stroke[n]) / 0.04), 1)
			for k in steps + 1:
				var point := stroke[n - 1].lerp(stroke[n], float(k) / steps)
				var bin := _bin(Vector2.UP.angle_to(point))
				_reach[bin] = maxf(_reach[bin], point.length())
	for guide in _guides:
		if not guide.inked:
			guide.place = _free_place(guide.place if guide.by_hand else SignReader.usual_place(sign_name, element), guide)
			guide.side = _free_side(guide)


## Notes which of them have been drawn over.
func note_ink(strokes: Array[PackedVector2Array]) -> void:
	for guide in _guides:
		guide.inked = guide.inked or _sides(sign_name, guide.place).all(func(side: float) -> bool: return _ink_near(strokes, side) > 0.6 * _length())
	queue_redraw()


func forget_ink() -> void:
	for guide in _guides:
		guide.inked = false
	queue_redraw()


## A symbol was read from the ink. If it was drawn somewhere else than the guides
## showed, one of them moves there.
func follow(which: String, strokes: Array[PackedVector2Array]) -> void:
	if which != sign_name:
		sign_name = which
		_guides.clear()
	for stroke in strokes:
		var there := Vector2.UP.angle_to(SignReader.middle(stroke))
		var guide := _near(there)
		if guide == null:
			for other in _guides:
				if not other.inked and (guide == null or _away(other, there) < _away(guide, there)):
					guide = other
			if guide == null:
				guide = _add(there)
			guide.place = _middle_of_ink(strokes, there)
			guide.shown = guide.place
			guide.by_hand = true
		guide.inked = true
	queue_redraw()


## The symbol that each stroke was most likely meant for.
func hints(strokes: Array[PackedVector2Array]) -> Array[String]:
	var meant: Array[String] = []
	for stroke in strokes:
		meant.append(sign_name if _near(Vector2.UP.angle_to(SignReader.middle(stroke))) else "")
	return meant


## Whether a stroke runs along one of them.
func follows(stroke: PackedVector2Array) -> bool:
	for guide in _guides:
		for line in SignReader.at(sign_name, guide.place):
			var off := 0.0
			for point in stroke:
				var least := INF
				for n in range(1, line.size()):
					least = minf(least, point.distance_to(Geometry2D.get_closest_point_to_segment(point, line[n - 1], line[n])))
				off += least / stroke.size()
			if off < 0.09:
				return true
	return false


# --- Carrying ---------------------------------------------------------------------------

func carrying() -> bool:
	return _carried != null


## Lifts a new one off its leaf.
func lift(which: String, at: Vector2) -> void:
	_carried = Guide.new()
	_carried.by_hand = true
	_carried_sign = which
	_by_knob = false
	_seated = 0.0
	_hand = at


## Takes hold of the knob here, if there is one.
func grab(at: Vector2) -> bool:
	for guide in _guides:
		if not guide.inked and _px(_knob(guide)).distance_to(_px(at)) < KNOB_TOUCH:
			_guides.erase(guide)
			guide.by_hand = true
			_carried = guide
			_carried_sign = sign_name
			_by_knob = true
			_seated = 1.0
			_hand = at
			return true
	return false


func carry(at: Vector2) -> void:
	_hand = at
	if _carried and _over_page():
		var held := at if _by_knob else at + LIFT
		# Too near the middle, there is no telling which way it should go.
		if held.length() > 0.2:
			var wanted := Vector2.UP.angle_to(held) - (KNOB * _carried.side if _by_knob else 0.0)
			_carried.place = _free_place(wanted, _carried)
		if _seated < 0.05:
			_carried.shown = _carried.place


## Puts the carried one down here, or away.
func let_go() -> void:
	if _carried == null:
		return
	var guide := _carried
	_carried = null
	if _over_page():
		if _carried_sign != sign_name:
			sign_name = _carried_sign
			_guides.clear()
		guide.fresh = 1.0
		guide.side = _free_side(guide)
		_guides.append(guide)
	elif _guides.is_empty():
		sign_name = ""
	_above.queue_redraw()
	changed.emit()


func _over_page() -> bool:
	return page.has_point(_px(_hand if _by_knob else _hand + LIFT))


# --- Places ---------------------------------------------------------------------------

func _add(place: float) -> Guide:
	var guide := Guide.new()
	guide.place = place
	guide.shown = place
	guide.side = _free_side(guide)
	_guides.append(guide)
	return guide


## The place nearest to this one that is clear of the mark and of the others.
func _free_place(wanted: float, but: Guide) -> float:
	var best := wanted
	var least := INF
	for n in 121:
		var aside := deg_to_rad(3.0) * ceilf(n / 2.0) * (1.0 if n % 2 else -1.0)
		var crowd := 0.0
		for side in _sides(_carried_sign if _carried else sign_name, wanted + aside):
			crowd = maxf(crowd, _crowding(side, but))
		if absf(aside) + crowd * 20.0 < least:
			least = absf(aside) + crowd * 20.0
			best = wanted + aside
			if crowd == 0.0:
				break
	return best


## The knob goes on the side with more room.
func _free_side(guide: Guide) -> float:
	var after := _crowding(guide.place + KNOB, guide)
	return 1.0 if after <= _crowding(guide.place - KNOB, guide) else -1.0


## How much of a place is taken up already.
func _crowding(place: float, but: Guide) -> float:
	var crowd := 0.0
	for n in range(-3, 4):
		crowd = maxf(crowd, _reach[posmod(_bin(place) + n, BINS)] - ROOM)
	if _carried == null or _carried_sign == sign_name:
		for guide in _guides:
			if guide != but:
				crowd = maxf(crowd, APART - _away(guide, place))
	return crowd


## Part and Join are drawn on both sides of the mark.
func _sides(which: String, place: float) -> Array[float]:
	return [place, place + PI] if which in SignReader.ON_BOTH_SIDES else [place]


func _away(guide: Guide, place: float) -> float:
	var least := INF
	for side in _sides(sign_name, guide.place):
		least = minf(least, absf(angle_difference(side, place)))
	return least


func _near(place: float) -> Guide:
	for guide in _guides:
		if _away(guide, place) < APART / 2.0:
			return guide
	return null


func _bin(angle: float) -> int:
	return posmod(roundi(angle / TAU * BINS), BINS)


## The middle of the ink by this place.
func _middle_of_ink(strokes: Array[PackedVector2Array], place: float) -> float:
	var sum := Vector2.ZERO
	for stroke in strokes:
		var way := SignReader.middle(stroke).normalized()
		if absf(angle_difference(Vector2.UP.angle_to(way), place)) < APART / 2.0:
			sum += way
	return Vector2.UP.angle_to(sum)


## How much ink there is by this place, and how much one side of the symbol takes.
func _ink_near(strokes: Array[PackedVector2Array], place: float) -> float:
	var ink := 0.0
	for stroke in strokes:
		if absf(angle_difference(Vector2.UP.angle_to(SignReader.middle(stroke)), place)) < APART / 2.0:
			for n in range(1, stroke.size()):
				ink += stroke[n - 1].distance_to(stroke[n])
	return ink


func _length() -> float:
	var length := 0.0
	for line: Array in SignReader.SHAPES[sign_name]:
		for n in range(1, line.size()):
			length += Vector2(line[n - 1][0], line[n - 1][1]).distance_to(Vector2(line[n][0], line[n][1]))
	return length


# --- Drawing ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	var soft := 1.0 - exp(-18.0 * delta)
	var going := false
	for guide in _guides:
		going = going or guide.fresh > 0.0 or absf(angle_difference(guide.shown, guide.place)) > 0.002
		guide.shown = lerp_angle(guide.shown, guide.place, soft)
		guide.fresh = move_toward(guide.fresh, 0.0, delta / 0.8)
	if _carried:
		_carried.shown = lerp_angle(_carried.shown, _carried.place, soft)
		_seated = lerpf(_seated, 1.0 if _over_page() else 0.0, soft)
		_above.queue_redraw()
	var band := move_toward(_band, 1.0 if _carried else 0.0, delta * 6.0)
	if going or band != _band or _carried:
		_band = band
		queue_redraw()


func _px(point: Vector2) -> Vector2:
	return (point / SpellPaper.EDGE + Vector2.ONE) * size / 2.0


func _ring() -> float:
	return size.x / 2.0 / SpellPaper.EDGE


func _knob(guide: Guide) -> Vector2:
	return Vector2.UP.rotated(guide.shown + KNOB * guide.side) * OUT


func _draw() -> void:
	if _band > 0.0:
		# Where a symbol can go.
		draw_arc(size / 2.0, _ring() * OUT, 0, TAU, 96, Color(BookPrint.RED, 0.1 * _band), _ring() * 0.34)
	for guide in _guides:
		if guide.inked:
			continue
		# It comes down like a stamp, and swings a little to show that it can slide.
		var swing := 0.11 * guide.fresh * sin((1.0 - guide.fresh) * 15.0)
		for side in _sides(sign_name, guide.shown + swing):
			_draw_symbol(self, sign_name, _px(Vector2.UP.rotated(side) * OUT), side, 1.0 + 0.3 * maxf(guide.fresh * 3.0 - 2.0, 0.0), Color(BookPrint.RED, lerpf(PALE, 0.95, guide.fresh)))
		_draw_knob(self, _px(Vector2.UP.rotated(guide.shown + swing + KNOB * guide.side) * OUT), guide.shown + swing + KNOB * guide.side)


func _draw_carried() -> void:
	if _carried == null:
		return
	var eased := smoothstep(0.0, 1.0, _seated)
	var seat := Vector2.UP.rotated(_carried.shown) * OUT
	var at := _px((_hand + LIFT).lerp(seat, eased))
	var turn := lerp_angle(0.0, _carried.shown, eased)
	if eased < 0.98:
		_draw_symbol(_above, _carried_sign, at + Vector2(5, 8), turn, 1.12, Color(BookPrint.BLACK, 0.2 * (1.0 - eased)))
	_draw_symbol(_above, _carried_sign, at, turn, lerpf(1.12, 1.0, eased), BookPrint.RED)
	if _carried_sign in SignReader.ON_BOTH_SIDES:
		_draw_symbol(_above, _carried_sign, _px(-seat), _carried.shown + PI, 1.0, Color(BookPrint.RED, 0.75 * eased))
	if _by_knob and eased > 0.5:
		_draw_knob(_above, _px(_knob(_carried)), _carried.shown + KNOB * _carried.side)


## One side of a symbol, turned to face this way.
func _draw_symbol(on: Control, which: String, at: Vector2, turn: float, large: float, color: Color) -> void:
	for line: Array in SignReader.SHAPES[which]:
		var path := PackedVector2Array()
		for point: Array in line:
			path.append(at + Vector2(point[0], OUT - point[1]).rotated(turn) * _ring() * large)
		on.draw_polyline(path, color, 9.0 * large, true)


## A small round grip with an arrow each way along the ring.
func _draw_knob(on: Control, at: Vector2, turn: float) -> void:
	on.draw_circle(at, 18.0, Color("f4ead0"), true, -1.0, true)
	on.draw_arc(at, 17.0, 0, TAU, 36, BookPrint.RED, 2.2, true)
	for way: float in [-1.0, 1.0]:
		var tip := Vector2(12.5 * way, 0)
		on.draw_colored_polygon([at + tip.rotated(turn), at + (tip + Vector2(-9.0 * way, -6.5)).rotated(turn), at + (tip + Vector2(-9.0 * way, 6.5)).rotated(turn)], BookPrint.RED)
