class_name PageSheet
extends TouchZone
## The part of a page that a spell is put together on. Elements and symbols are
## dragged onto it, and the quill inks each one where it is let go. Elements go to the
## middle and arrange themselves. Symbols go anywhere else, and move aside for each
## other. Places are in rings from the middle, y down.

## Something was put down, moved or taken away.
signal changed
## What is being carried has moved, and might mean something else now.
signal tried
## The ring has been inked all the way round.
signal ringed
signal hint(words: String)
## A finger has swept across an empty part: 1 for the next page, -1 for the last one.
signal swept(way: int)

## Half of a symbol, half of the room it needs, and how near two of them can be.
const SYMBOL := 0.13
const HALF := 0.15
const APART := 0.3
## Half the width of the ring's line, with a little room beside it.
const LINE := 0.02
## How far from the middle of its side a symbol can go and still count for it.
const SIDE := PI / 8.0 - 0.01
## A carried one hangs this far above the finger, which would hide it.
const LIFT := Vector2(0, -0.32)
## A finger this near to one can take hold of it, and it does once it has moved this
## far, in pixels.
const TOUCH := 38.0
const DRAG := 12.0
const SWEEP := 110.0
## How often they nudge each other before it is clear that there is no room.
const NUDGES := 60
## Seconds that the quill takes to go round the ring.
const RINGING := 0.62
## Where a tap puts a symbol, in degrees from the top. The others go wherever there is
## most room.
const USUAL := {"push": 0.0, "zap": 0.0, "bolt": 0.0, "laser": 0.0, "spread": 90.0, "orbit": 90.0, "raise": -45.0, "stasis": 180.0, "pull": 180.0}

var page: BookPages.Page
## The whole page, in this sheet's own pixels.
var whole := Rect2()

var _marks: Array[InkMark] = []
var _carried: InkMark
## It has only just come from the left page.
var _is_new := false
## The mark under the finger, until it is clear that it is to be moved.
var _touched: InkMark
var _touched_at := Vector2.ZERO
var _hand := Vector2.ZERO
var _over := false
var _fits := true
## The part of the page that symbols can be on, in rings, and what is in the way there.
var _room := Rect2(-1.4, -1.4, 2.8, 2.8)
var _in_the_way: Array[Rect2] = []

var _ring := Node2D.new()
var _ink := Node2D.new()
## What is carried, and the quill, go over everything else.
var _above := Node2D.new()
## How far round the ring has been inked, from 0 to 1.
var _round := 0.0
var _closing := false
## How clearly the two bands show, and the quill, and where its point is, in pixels.
var _bands := 0.0
var _quill := 0.0
var _pen := Vector2.ZERO


func _init(its_page: BookPages.Page = null) -> void:
	super()
	page = its_page if its_page else BookPages.Page.new()
	use_parent_material = true
	for part: Node2D in [_ring, _ink, _above]:
		part.use_parent_material = true
		add_child(part)
	_ring.draw.connect(_draw_ring)
	_above.z_index = 1
	_above.draw.connect(_draw_quill)
	for mark in page.marks:
		_add(InkMark.new(mark.id, mark.at))
	_round = 1.0 if page.is_finished() else 0.0
	resized.connect(_on_resized)


func _ready() -> void:
	_on_resized()


## Pixels from the middle to the ring.
func unit() -> float:
	return size.x / 2.0 / PagePlan.EDGE


## Where the pen is, in rings from the middle.
func pen() -> Vector2:
	return _pen / unit()


## Says which part of the page symbols can be on, in this sheet's own pixels.
func set_room(room: Rect2, in_the_way: Array[Rect2]) -> void:
	var from := (room.position - size / 2.0) / unit() + Vector2.ONE * HALF
	_room = Rect2(from, (room.end - size / 2.0) / unit() - Vector2.ONE * HALF - from)
	_in_the_way.clear()
	for thing in in_the_way:
		_in_the_way.append(Rect2((thing.position - size / 2.0) / unit(), thing.size / unit()).grow(HALF))


func _on_resized() -> void:
	for part: Node2D in [_ring, _ink, _above]:
		part.position = size / 2.0
	_arrange()
	for one in _marks:
		one.unit = unit()
		one.settle()


# --- What is on it ------------------------------------------------------------------

## Everything on the page: {id, at}. What is being carried counts for as long as it is
## over a place where it can go.
func marks() -> Array[Dictionary]:
	var those: Array[Dictionary] = []
	for one in _marks:
		if one != _carried or _over and _fits:
			those.append({id = one.id, at = one.at})
	return those


## Puts another of these on the page, in the first good place.
func add(id: String) -> void:
	if _carried or _closing or not _can_take(id):
		return
	var before := marks()
	var one := InkMark.new(id)
	_add(one)
	if PageMarks.is_element(id):
		_arrange()
	else:
		one.half = SYMBOL
		one.home = _usual_place(id)
		if not _make_room(one):
			_drop(one)
			_put_back()
			hint.emit("There's no room there for another %s. You can still drag one to another side." % PageMarks.facts(id).name)
			return
		_stay()
	one.settle()
	one.ink()
	_note(before)


func clear() -> void:
	if _marks.is_empty() or _closing:
		return
	let_go()
	var before := marks()
	for one: InkMark in _marks.duplicate():
		_drop(one)
	_note(before)


## Takes back the last change, whatever it was.
func undo() -> void:
	if page.past.is_empty() or _closing:
		return
	let_go()
	var left := _marks.duplicate()
	var next: Array[InkMark] = []
	for mark: Dictionary in page.past.pop_back():
		var best: InkMark = null
		for one: InkMark in left:
			if one.id == mark.id and (best == null or one.home.distance_to(mark.at) < best.home.distance_to(mark.at)):
				best = one
		if best:
			left.erase(best)
		else:
			best = InkMark.new(mark.id, mark.at)
			_add(best)
			best.half = SYMBOL
			best.settle()
			best.ink()
		best.home = mark.at
		best.at = mark.at
		next.append(best)
	for one: InkMark in left:
		_drop(one)
	_marks = next
	_arrange()
	_tell_page()


func _add(one: InkMark) -> void:
	_marks.append(one)
	one.unit = unit()
	_ink.add_child(one)


func _drop(one: InkMark) -> void:
	_marks.erase(one)
	one.fade()


func _can_take(id: String) -> bool:
	var is_element := PageMarks.is_element(id)
	var there := (_elements() if is_element else _symbols()).size()
	if there < (PagePlan.MOST_ELEMENTS if is_element else PagePlan.MOST_SYMBOLS):
		return true
	hint.emit("%s is the most that will go on one page." % ("Twelve elements" if is_element else "Fourteen symbols"))
	return false


## Remembers how it was before, so that it can be taken back.
func _note(before: Array[Dictionary]) -> void:
	page.past.append(before)
	_tell_page()


func _tell_page() -> void:
	page.marks = marks()
	# Anything that has been moved leaves the ring open again.
	_round = 1.0 if page.is_finished() else 0.0
	_ring.queue_redraw()
	changed.emit()


## The quill goes round the ring, and the spell is finished.
func close_ring() -> void:
	let_go()
	_closing = true
	_round = 0.0


func is_closing() -> bool:
	return _closing


# --- Places -------------------------------------------------------------------------

func _elements() -> Array[InkMark]:
	return _marks.filter(func(one: InkMark) -> bool: return PageMarks.is_element(one.id))


func _symbols() -> Array[InkMark]:
	return _marks.filter(func(one: InkMark) -> bool: return not PageMarks.is_element(one.id))


## Where this many elements sit in the middle, and half the size of each. One is by
## itself, a few are in a circle, and many in a circle with some inside it.
static func seats(count: int) -> Dictionary:
	if count < 2:
		return {half = 0.24, spots = [Vector2.ZERO]}
	var inner := 0 if count < 7 else (1 if count < 10 else 3)
	var outer := count - inner
	var part := sin(PI / outer)
	var half := PagePlan.MIDDLE * part / (1.1 * (1.0 + part))
	if inner == 3:
		half = minf(half, 0.114)
	var spots: Array[Vector2] = []
	for n in outer:
		# Two sit side by side.
		spots.append(Vector2.UP.rotated(TAU * n / outer - (PI / 2.0 if outer == 2 else 0.0)) * (PagePlan.MIDDLE - half * 1.1))
	for n in inner:
		spots.append(Vector2.DOWN.rotated(TAU * n / inner) * half * (1.27 if inner == 3 else 0.0))
	return {half = half * 0.86, spots = spots}


## Elements share out the middle.
func _arrange() -> void:
	var those := _elements()
	if _carried and not _over:
		those.erase(_carried)
	var places := seats(those.size())
	for n in those.size():
		those[n].half = places.half
		those[n].home = places.spots[n]
		if those[n] != _carried or _is_seated():
			those[n].at = places.spots[n]


## Moves symbols aside for each other. Each of them stays in its own band, and on its
## own side if that matters. The one in the hand gives way least. False if they can't
## all fit.
func _make_room(firm: InkMark) -> bool:
	var those := _symbols()
	for one in those:
		one.at = _kept(one, one.home)
	for nudge in NUDGES:
		var worst := 0.0
		for i in those.size():
			for j in range(i + 1, those.size()):
				var by := those[j].at - those[i].at
				var short := APART - by.length()
				if short <= 0.0:
					continue
				worst = maxf(worst, short)
				var way := by.normalized() if by.length() > 0.01 else Vector2.RIGHT.rotated(i * 2.4 + j)
				var share := 0.12 if those[i] == firm else (0.88 if those[j] == firm else 0.5)
				those[i].at -= way * short * share
				those[j].at += way * short * (1.0 - share)
		for one in those:
			one.at = _kept(one, one.at)
		if worst < 0.01:
			return true
	return false


## The nearest place to this where a symbol still means what it did where it was put.
func _kept(one: InkMark, place: Vector2) -> Vector2:
	if place.length() < 0.01:
		place = Vector2(0, -0.01)
	if InkMark.has_side(one.id):
		var off := angle_difference(InkMark.side(one.home) * PI / 4.0, atan2(place.x, -place.y))
		if absf(off) > SIDE:
			place = place.rotated(signf(off) * SIDE - off)
	if one.home.length() < PagePlan.RING:
		return place.normalized() * clampf(place.length(), PagePlan.MIDDLE + HALF, PagePlan.RING - HALF - LINE)
	place = place.clamp(_room.position, _room.end)
	for thing in _in_the_way:
		if thing.has_point(place):
			# Towards the middle, by the shorter way out.
			var out := Vector2(thing.end.x if thing.get_center().x < 0.0 else thing.position.x, thing.end.y if thing.get_center().y < 0.0 else thing.position.y)
			if absf(out.x - place.x) < absf(out.y - place.y):
				place.x = out.x
			else:
				place.y = out.y
	return place.normalized() * maxf(place.length(), PagePlan.RING + HALF + LINE)


## They stay where they have moved to.
func _stay() -> void:
	for one in _symbols():
		one.home = one.at


## They go back to where they were.
func _put_back() -> void:
	for one in _symbols():
		if one != _carried:
			one.at = one.home


func _usual_place(id: String) -> Vector2:
	var out := PagePlan.RING - HALF * 1.5
	if USUAL.has(id):
		# Each further one starts a little to the side, so that it knows which way to go.
		var there := _symbols().filter(func(one: InkMark) -> bool: return one.id == id).size() - 1
		return Vector2.UP.rotated(deg_to_rad(USUAL[id]) + (0.1 if there % 2 else -0.1) * there) * out
	var best := Vector2.ZERO
	var most := -1.0
	for n in 16:
		var spot := Vector2.UP.rotated(TAU * (n + 0.5) / 16.0) * out
		# The top is left free for whatever says where the spell goes.
		var room := 0.0 if absf(spot.angle_to(Vector2.UP)) > 0.5 else -0.2
		room += _symbols().reduce(func(least: float, one: InkMark) -> float: return minf(least, spot.distance_to(one.home)) if one.home else least, 1.0)
		if room > most + 0.001:
			most = room
			best = spot
	return best


# --- Carrying -----------------------------------------------------------------------

func carrying() -> bool:
	return _carried != null


## Takes a new one from the left page. False if no more can go on this one.
func lift(id: String, there: Vector2) -> bool:
	if _carried or _closing or not _can_take(id):
		return false
	var one := InkMark.new(id, _on_sheet(there) + LIFT)
	one.inked = 0.0
	one.half = 0.17 if PageMarks.is_element(id) else SYMBOL
	_add(one)
	one.settle()
	_hold(one, true)
	carry(there)
	return true


func touch_down(there: Vector2) -> void:
	_touched_at = there
	_touched = null
	if _closing or _carried:
		return
	var least := TOUCH
	for one in _marks:
		var away := (_on_sheet(there) - one.at).length() * unit() - (one.half - SYMBOL) * unit() * 0.6
		if away < least:
			least = away
			_touched = one


func touch_move(there: Vector2) -> void:
	if _touched and there.distance_to(_touched_at) > DRAG:
		_hold(_touched, false)
		_touched = null
	carry(there)


func touch_up(there: Vector2) -> void:
	var by := there - _touched_at
	if _carried:
		carry(there)
		let_go()
	elif _touched == null and absf(by.x) > SWEEP and absf(by.x) > absf(by.y) * 1.6:
		swept.emit(-1 if by.x > 0.0 else 1)
	_touched = null


func _on_sheet(there: Vector2) -> Vector2:
	return (there - global_position - size / 2.0) / unit()


func _hold(one: InkMark, is_new: bool) -> void:
	_carried = one
	_is_new = is_new
	one.held = true
	one.reparent(_above)


## Moves what is carried to this finger. The others make room for it as it goes.
func carry(there: Vector2) -> void:
	if _carried == null:
		return
	_hand = _on_sheet(there) + LIFT
	_over = whole.has_point(_hand * unit() + size / 2.0)
	_fits = true
	if PageMarks.is_element(_carried.id):
		_carried.at = _hand
		if _over:
			_take_seat()
		_arrange()
	else:
		var from := _carried.home
		_carried.home = _hand
		_fits = _over and _make_room(_carried)
		if not _fits:
			_put_back()
			_carried.at = _hand
			_carried.home = from
	_carried.is_pale = not _over and not _is_new or _over and not _fits
	tried.emit()


## Puts it down here, or back in the book if it is off the page.
func let_go() -> void:
	if _carried == null:
		return
	var before := page.marks
	var one := _carried
	var stays := _over and _fits
	_carried = null
	one.held = false
	one.is_pale = false
	one.reparent(_ink)
	if stays:
		_stay()
		if _is_new:
			one.ink()
	elif _over and not _is_new:
		hint.emit("There's no room for it there.")
		_put_back()
	else:
		if _over:
			hint.emit("There's no room for it there.")
		_drop(one)
		_put_back()
	_arrange()
	if marks() == before:
		changed.emit()
	else:
		_note(before)


## A carried element takes the place in the circle that is nearest to it.
func _take_seat() -> void:
	var others := _elements()
	others.erase(_carried)
	var spots: Array = seats(others.size() + 1).spots
	var nearest := 0
	for n in spots.size():
		if spots[n].distance_to(_hand) < spots[nearest].distance_to(_hand):
			nearest = n
	_marks.erase(_carried)
	if nearest < others.size():
		_marks.insert(_marks.find(others[nearest]), _carried)
	else:
		_marks.append(_carried)


## Whether a carried element is over the middle, where it belongs.
func _is_seated() -> bool:
	return _over and _hand.length() < PagePlan.MIDDLE + 0.12


# --- Drawing ------------------------------------------------------------------------

func _process(delta: float) -> void:
	var is_symbol := _carried != null and not PageMarks.is_element(_carried.id)
	var bands := move_toward(_bands, 1.0 if is_symbol and _over else 0.0, delta * 7.0)
	if bands > 0.0 or bands != _bands:
		_bands = bands
		queue_redraw()
	if _closing:
		_round = minf(_round + delta / RINGING, 1.0)
		_ring.queue_redraw()
	var busy := _closing
	for one in _marks:
		if one.inking:
			busy = true
			_pen = one.position + one.pen.rotated(one.rotation) * one.scale
	var quill := move_toward(_quill, 1.0 if busy else 0.0, delta * 9.0)
	if quill != _quill or busy:
		_quill = quill
		_above.queue_redraw()
	if _closing and _round >= 1.0:
		_closing = false
		page.close_ring()
		ringed.emit()


## While a symbol is carried: which band it would go in, and what that means.
func _draw() -> void:
	if _bands <= 0.0:
		return
	var middle := size / 2.0
	for band in 2:
		var on := _carried != null and (band == 1) == (_carried.at.length() >= PagePlan.RING)
		var color := BookPrint.RED if on else BookPrint.BLACK
		if on:
			draw_arc(middle, unit() * (1.25 if band else 0.75), 0, TAU, 72, Color(color, 0.06 * _bands), unit() * 0.46)
		BookPrint.round_line(self, "when it lands" if band else "as it leaves your hand", middle, unit() * (1.085 if band else 0.915), 19, Color(color, (0.95 if on else 0.5) * _bands))


func _draw_ring() -> void:
	var ring := unit() * PagePlan.RING
	# A tick for each of the eight sides.
	for n in 8:
		var way := Vector2.UP.rotated(n * PI / 4.0)
		_ring.draw_line(way * (ring - 9.0), way * (ring + 9.0), Color(BookPrint.BLACK, 0.45), 2.0, true)
	if _round < 1.0:
		for n in 64:
			var from := TAU * (n + 0.25) / 64.0
			_ring.draw_arc(Vector2.ZERO, ring, from, from + TAU * 0.5 / 64.0, 3, Color(BookPrint.BLACK, 0.4), 2.6)
	if _round > 0.0:
		var end := BookPrint.quill(_ring, [_circle(120)], ring, Hud.INK, _round)
		if _closing:
			_pen = end


func _draw_quill() -> void:
	if _quill > 0.0:
		BookPrint.feather(_above, _pen, _quill)


static func _circle(steps: int) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for n in steps + 1:
		ring.append(Vector2.UP.rotated(TAU * n / steps))
	return ring


## Every line on a page, in the order the quill draws them. The ring comes last.
static func lines(those: Array[Dictionary]) -> Array[PackedVector2Array]:
	var all: Array[PackedVector2Array] = []
	var elements := those.filter(func(mark: Dictionary) -> bool: return PageMarks.is_element(mark.id)).size()
	var half: float = seats(elements).half
	for mark in those:
		var place := Transform2D(InkMark.turned(mark.id, mark.at), Vector2.ONE * (half if PageMarks.is_element(mark.id) else SYMBOL), 0.0, mark.at)
		for stroke in PageMarks.strokes(mark.id):
			all.append(place * stroke)
	all.append(_circle(72))
	return all
