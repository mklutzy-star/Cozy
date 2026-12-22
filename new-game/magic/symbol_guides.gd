class_name SymbolGuides
extends Control
## The red symbols on the sheet that show where to draw. They sit between the mark
## and the ring and turn to face out from the middle. A knob outside the ring
## slides each of them round. Off the page, a symbol hangs above the finger that
## carries it. Everything here is in the sheet's measure, where the ring is 1.0
## from the middle.

## Something was put down or taken away.
signal changed

## How far round the ring from each other they have to be. Ten fit.
const APART := 0.62
## A mark that reaches further out than this is in the way.
const ROOM := 0.61
## Places to fill first, as angles from the top in degrees.
const PLACES := [0, 180, 108, -108, 72, -72, 36, -36, 144, -144]
## How far out the knobs are, and where a finger takes hold of one: no further in
## than this, so that it doesn't get in the way of drawing the ring.
const KNOB := 1.1
const KNOB_FROM := 1.055
const KNOB_TOUCH := 30.0
## Dragged further out than this by its knob, a symbol goes back in the book.
const GONE := 1.5
## A carried symbol is this far above the finger, which would hide it.
const LIFT := Vector2(0, -0.3)
const BINS := 72
const PALE := 0.45


## One place on the sheet to draw a symbol, as an angle from the top.
class Guide:
	var symbol := ""
	## What it was put down as. "" if it is only here because something was drawn.
	var meant := ""
	var place := 0.0
	## Where it looks to be, on its way there.
	var shown := 0.0
	## The player chose this place.
	var by_hand := false
	var inked := false
	## 1 when it has just been put down, then less.
	var fresh := 1.0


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
var _by_knob := false
## False when there is nowhere to put the carried one.
var _fits := true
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

## Puts another of these in the first free place. False if there is none.
func add(which: String) -> bool:
	var guide := _new_guide(which)
	guide.place = _usual_place(which, guide)
	if is_nan(guide.place):
		return false
	guide.shown = guide.place
	_guides.append(guide)
	queue_redraw()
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


## Every modifier on the sheet, drawn or not: {id, place}.
func modifiers() -> Array[Dictionary]:
	return placed().filter(func(one: Dictionary) -> bool: return not Symbols.SIGNS.has(one.id))


## Every symbol on the sheet, drawn or not: {id, place}.
func placed() -> Array[Dictionary]:
	var those: Array[Dictionary] = []
	for guide in _guides:
		those.append({id = guide.symbol, place = guide.place})
	return those


## How many are still to be drawn.
func left() -> int:
	return _guides.filter(func(guide: Guide) -> bool: return not guide.inked).size()


## How many of this symbol are on the sheet, drawn or not.
func count(which: String) -> int:
	return _guides.filter(func(guide: Guide) -> bool: return guide.symbol == which).size()


## The mark changed, so they move out of its way.
func make_room(mark: Array[PackedVector2Array]) -> void:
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
			var place := _free_place(guide.symbol, guide.place, guide)
			if not is_nan(place):
				guide.place = place


## Notes which of them have been drawn over.
func note_ink(drawn: Array[DrawnSymbol]) -> void:
	for guide in _guides:
		guide.inked = guide.inked or _covered(guide, drawn)
	queue_redraw()


func _covered(guide: Guide, drawn: Array[DrawnSymbol]) -> bool:
	return Symbols.sides(guide.symbol, guide.place).all(func(side: float) -> bool: return _ink_near(drawn, side) > 0.6 * _length(guide.symbol))


## Whether what was drawn at this place is still less than the symbol shown there.
func unfinished(drawn: DrawnSymbol) -> bool:
	var guide := near(drawn.place)
	return guide != null and not guide.inked and drawn.ink() < 0.6 * _length(guide.symbol)


## All the ink is gone, so they show again as they were.
func forget_ink() -> void:
	for guide in _guides.duplicate():
		_unmark(guide)
	queue_redraw()


## The ink of this one is gone.
func forget(drawn: DrawnSymbol) -> void:
	var guide := near(drawn.place)
	if guide:
		_unmark(guide)
	queue_redraw()


func _unmark(guide: Guide) -> void:
	guide.inked = false
	guide.symbol = guide.meant
	if guide.meant == "":
		_guides.erase(guide)


## A symbol was read. If it isn't what a guide showed, one of them changes to it.
func follow(drawn: DrawnSymbol, all: Array[DrawnSymbol]) -> void:
	var guide := near(drawn.place)
	if guide == null:
		# Drawn somewhere else than its guide showed.
		for other in _guides:
			if other.symbol == drawn.id and not other.inked:
				guide = other
				break
		if guide == null:
			guide = Guide.new()
			guide.shown = drawn.place
			guide.fresh = 0.0
			_guides.append(guide)
		guide.place = drawn.place
		guide.by_hand = true
	guide.symbol = drawn.id
	guide.inked = guide.meant != drawn.id or _covered(guide, all)
	drawn.by_hand = guide.by_hand
	queue_redraw()


## The guide at this place, if there is one.
func near(place: float) -> Guide:
	for guide in _guides:
		if _away(guide, place) < APART / 2.0:
			return guide
	return null


# --- Carrying ---------------------------------------------------------------------------

func carrying() -> bool:
	return _carried != null


## Lifts a new one off its leaf.
func lift(which: String, at: Vector2) -> void:
	_carried = _new_guide(which)
	_carried.by_hand = true
	_by_knob = false
	_seated = 0.0
	_hand = at


## Takes hold of the knob here, if there is one.
func grab(at: Vector2) -> bool:
	if at.length() < KNOB_FROM:
		return false
	for guide in _guides:
		if not guide.inked and _px(_knob(guide)).distance_to(_px(at)) < KNOB_TOUCH:
			_guides.erase(guide)
			guide.by_hand = true
			_carried = guide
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
			var place := _free_place(_carried.symbol, Vector2.UP.angle_to(held), _carried)
			_fits = not is_nan(place)
			if _fits:
				_carried.place = place
		if _seated < 0.05:
			_carried.shown = _carried.place


## Puts the carried one down here, or away. False if there was no room for it.
func let_go() -> bool:
	if _carried == null:
		return true
	var guide := _carried
	_carried = null
	var over := _over_page()
	if over and _fits:
		if Symbols.SIGNS.has(guide.symbol) and sign_name != guide.symbol:
			choose("")
		guide.fresh = 1.0
		_guides.append(guide)
	_above.queue_redraw()
	changed.emit()
	return _fits or not over


func _over_page() -> bool:
	return _hand.length() < GONE if _by_knob else page.has_point(_px(_hand + LIFT))


# --- Places ---------------------------------------------------------------------------

func _new_guide(which: String) -> Guide:
	var guide := Guide.new()
	guide.symbol = which
	guide.meant = which
	return guide


## Where a new one goes: its usual place, or the first that is free. NAN if the
## ring is full.
func _usual_place(which: String, guide: Guide) -> float:
	var wanted: Array = [rad_to_deg(Symbols.usual_place(which))] + PLACES
	for place: float in wanted:
		if _crowd(which, deg_to_rad(place), guide) <= 0.001:
			return deg_to_rad(place)
	return _free_place(which, 0.0, guide)


## The place nearest to this one that is clear of the mark and of the others, or
## NAN if there is none.
func _free_place(which: String, wanted: float, but: Guide) -> float:
	for n in 121:
		var aside := deg_to_rad(3.0) * ceilf(n / 2.0) * (1.0 if n % 2 else -1.0)
		if _crowd(which, wanted + aside, but) <= 0.001:
			return wanted + aside
	return NAN


func _crowd(which: String, place: float, but: Guide) -> float:
	var crowd := 0.0
	for side in Symbols.sides(which, place):
		for n in range(-2, 3):
			crowd = maxf(crowd, _reach[posmod(_bin(side) + n, BINS)] - ROOM)
		for guide in _guides:
			if guide != but:
				crowd = maxf(crowd, APART - _away(guide, side))
	return crowd


func _away(guide: Guide, place: float) -> float:
	var least := INF
	for side in Symbols.sides(guide.symbol, guide.place):
		least = minf(least, absf(angle_difference(side, place)))
	return least


func _bin(angle: float) -> int:
	return posmod(roundi(angle / TAU * BINS), BINS)


## How much ink there is by this place, and how much one side of a symbol takes.
func _ink_near(drawn: Array[DrawnSymbol], place: float) -> float:
	var ink := 0.0
	for one in drawn:
		if absf(angle_difference(one.place, place)) < APART / 2.0:
			ink += one.ink()
	return ink


func _length(which: String) -> float:
	return DrawnSymbol.length(Symbols.strokes(which), 1.0) * Symbols.UNIT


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
		_seated = lerpf(_seated, 1.0 if _over_page() and _fits else 0.0, soft)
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
	return Vector2.UP.rotated(guide.shown) * KNOB


func _draw() -> void:
	if _band > 0.0:
		# Where a symbol can go.
		draw_arc(size / 2.0, _ring() * Symbols.OUT, 0, TAU, 96, Color(BookPrint.RED, 0.1 * _band), _ring() * 0.34)
	for guide in _guides:
		if guide.inked:
			continue
		# It comes down like a stamp, and swings a little to show that it can slide.
		var swing := 0.11 * guide.fresh * sin((1.0 - guide.fresh) * 15.0)
		for side in Symbols.sides(guide.symbol, guide.shown + swing):
			_draw_symbol(self, guide.symbol, _px(Vector2.UP.rotated(side) * Symbols.OUT), side, 1.0 + 0.3 * maxf(guide.fresh * 3.0 - 2.0, 0.0), Color(BookPrint.RED, lerpf(PALE, 0.95, guide.fresh)))
		_draw_knob(self, guide.shown + swing)


func _draw_carried() -> void:
	if _carried == null:
		return
	var eased := smoothstep(0.0, 1.0, _seated)
	var seat := Vector2.UP.rotated(_carried.shown) * Symbols.OUT
	var at := _px((_hand + LIFT).lerp(seat, eased))
	var turn := lerp_angle(0.0, _carried.shown, eased)
	if eased < 0.98:
		_draw_symbol(_above, _carried.symbol, at + Vector2(5, 8), turn, 1.12, Color(BookPrint.BLACK, 0.2 * (1.0 - eased)))
	_draw_symbol(_above, _carried.symbol, at, turn, lerpf(1.12, 1.0, eased), BookPrint.RED)
	if _carried.symbol in Symbols.ON_BOTH_SIDES:
		_draw_symbol(_above, _carried.symbol, _px(-seat), _carried.shown + PI, 1.0, Color(BookPrint.RED, 0.75 * eased))
	if _by_knob and eased > 0.5:
		_draw_knob(_above, _carried.shown)


## One side of a symbol, turned to face this way.
func _draw_symbol(on: Control, which: String, at: Vector2, turn: float, large: float, color: Color) -> void:
	BookPrint.strokes(on, Symbols.strokes(which), Transform2D(turn, at), Symbols.UNIT * _ring() * large, color, 7.0 * large)


## A small round grip with an arrow each way along the ring.
func _draw_knob(on: Control, turn: float) -> void:
	var at := _px(Vector2.UP.rotated(turn) * KNOB)
	on.draw_circle(at, 14.0, Color("f4ead0"), true, -1.0, true)
	on.draw_arc(at, 13.0, 0, TAU, 32, BookPrint.RED, 2.0, true)
	for way: float in [-1.0, 1.0]:
		var tip := Vector2(9.5 * way, 0)
		on.draw_colored_polygon([at + tip.rotated(turn), at + (tip + Vector2(-7.0 * way, -5.0)).rotated(turn), at + (tip + Vector2(-7.0 * way, 5.0)).rotated(turn)], BookPrint.RED)
