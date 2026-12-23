class_name LineSheet
extends TouchZone
## A page with a line on it. Marks from the left page go into its places and are read
## from left to right: how it goes, then the elements, then how much. The quill draws a
## bracket over what each "how much" changes, and a mark that would change nothing
## slides back into the book.

## Something was put down, moved or taken away.
signal changed
## What is being carried has moved, and might mean something else now.
signal tried
## The quill has drawn its line under it all.
signal finished
signal hint(words: String)
## A finger has swept across an empty part: 1 for the next page, -1 for the last one.
signal swept(way: int)

## Where the first row of places begins, from the top of the page.
const TOP := 136.0
## The most that one place is across, the room between two, and at the sides.
const TILE := 96.0
const GAP := 16.0
const SIDE := 20.0
## More places than this go on two rows.
const IN_A_ROW := 6
## Room under a row for the names, and from there to the next row.
const NAMES := 30.0
const BETWEEN := 32.0
## A carried mark hangs this far above the finger, which would hide it.
const LIFT := Vector2(0, -34)
## A finger takes hold of a mark once it has moved this far, and this far across turns
## the page.
const DRAG := 12.0
const SWEEP := 110.0
## How far above or below a row a finger still means a place in it.
const NEAR := 46.0
## Seconds for a bracket, for the line under it all, and for a mark to slide back.
const BRACKETS_IN := 0.32
const UNDERLINES_IN := 0.5
const SLIDES_IN := 0.4
## How high the first bracket stands over the places, each one over the one inside it,
## and how many can stand over each other.
const BRACKET := 9.0
const STEP := 8.0
const LEVELS := 4
## How wide the quill's line is here.
const INK := 2.6
## Room for the sentence that reads the line out.
const WORDS := 128.0
const PAPER := Color("f4ead0")
const EDGE := Color("7a5a2e")


## One mark on the line, where it is drawn just now.
class Tile:
	extends RefCounted
	var id := ""
	var at := Vector2.ZERO
	## Larger for a moment when it is put down.
	var grown := 1.0

	func _init(its_id: String, place: Vector2, its_size := 1.0) -> void:
		id = its_id
		at = place
		grown = its_size


var page: BookPages.Page
## The whole page, in this sheet's own pixels.
var whole := Rect2()
## The number at its foot.
var number := 1
## Where the card of a mark is on the left page, on the screen: Callable(id) -> Vector2.
## Marks slide back to there.
var home_of := Callable()
## What the line makes, for the frame at the foot of the page. Without one there is no
## frame.
var picture: Texture2D: set = _set_picture

var _tiles: Array[Tile] = []
## What is carried, the place it was taken from (-1 if it is from the left page), where
## it is, and the place it would take (-1 if none).
var _carried := ""
var _from := -1
var _hand := Vector2.ZERO
var _goes := -1
## The place under the finger, until it is clear that its mark is to be moved.
var _touched := -1
var _touched_at := Vector2.ZERO
## How large a place is, and where the middle of each one is.
var _side := TILE
var _slots: Array[Vector2] = []
var _in_a_row := 1
## Marks on their way back into the book: {id, from, to, gone}.
var _sliding: Array[Dictionary] = []
## The place of the more whose bracket the quill is drawing, and how much of it is there.
var _inking := -1
var _inked := 1.0
## How much of the line under it all is drawn.
var _under := 0.0
var _finishing := false
var _pen := Vector2.ZERO
var _quill := 0.0
## What is carried, what slides back and the quill go over everything else.
var _above := Node2D.new()


func _init(its_page: BookPages.Page = null) -> void:
	super()
	page = its_page if its_page else BookPages.Page.new()
	use_parent_material = true
	_above.use_parent_material = true
	_above.z_index = 1
	_above.draw.connect(_draw_above)
	add_child(_above)
	_under = 1.0 if page.is_finished() else 0.0
	resized.connect(lay_out)


func _ready() -> void:
	lay_out()


## How many places there are. A line that was made with more keeps them.
func places() -> int:
	return maxi(BookPages.places, page.line.size())


## What would be on the page if the carried mark were let go now.
func line() -> Array[String]:
	return _would_be() if carrying() else page.line


## Where the quill is from the middle of the line, about 1 at the edge of the page.
func pen() -> Vector2:
	return (_pen - Vector2(size.x / 2.0, TOP + _side / 2.0)) / (size.x / 2.0)


## Where the sentence that reads the line out goes, in this sheet's own pixels.
func words_room() -> Rect2:
	_measure()
	@warning_ignore("integer_division")
	var rows := (places() - 1) / _in_a_row + 1
	var names_end := TOP + (_side + NAMES + BETWEEN) * rows - BETWEEN
	return Rect2(SIDE + 8.0, names_end + 12.0, size.x - SIDE * 2.0 - 16.0, WORDS)


func _set_picture(value: Texture2D) -> void:
	picture = value
	queue_redraw()


## How many places go in a row, and how large they can be.
func _measure() -> void:
	var many := places()
	_in_a_row = many if many <= IN_A_ROW else ceili(many / 2.0)
	_side = minf(TILE, (size.x - SIDE * 2.0 - GAP * (_in_a_row - 1)) / _in_a_row)


## Works out where each place is. The marks go straight to theirs.
func lay_out() -> void:
	var many := places()
	_measure()
	var left := (size.x - _side * _in_a_row - GAP * (_in_a_row - 1)) / 2.0
	_slots.clear()
	for n in many:
		@warning_ignore("integer_division")
		var row := n / _in_a_row
		_slots.append(Vector2(left + _side / 2.0 + (_side + GAP) * (n % _in_a_row), TOP + _side / 2.0 + (_side + NAMES + BETWEEN) * row))
	if _tiles.size() != page.line.size():
		_tiles.clear()
		for n in page.line.size():
			_tiles.append(Tile.new(page.line[n], _slots[n]))
	else:
		for n in _tiles.size():
			_tiles[n].at = _slots[n]
	queue_redraw()


# --- What is on it ----------------------------------------------------------------------

func add(id: String) -> void:
	if carrying() or _finishing:
		return
	var next := page.line.duplicate()
	var comes_from := _home(id)
	if SpellLine.HOWS.has(id):
		if not next.is_empty() and SpellLine.HOWS.has(next[0]):
			next[0] = id
		else:
			next.insert(0, id)
		_set_line(next, 0, comes_from)
	elif next.size() >= places():
		_slide_back(id, _slots[-1])
		hint.emit(_full())
	else:
		next.append(id)
		_set_line(next, next.size() - 1, comes_from)


func clear() -> void:
	if page.line.is_empty() or _finishing or carrying():
		return
	var none: Array[String] = []
	_set_line(none)


func undo() -> void:
	if page.past.is_empty() or _finishing or carrying():
		return
	var before: Array[String] = []
	before.assign(page.past.pop_back())
	_set_line(before, -1, Vector2.ZERO, false)


func finish() -> void:
	let_go()
	_finishing = true
	_inking = -1
	_under = 0.0


func is_finishing() -> bool:
	return _finishing


## Puts these on the page. What changes nothing among them slides back into the book.
## `placed` is the one that has only just come, from `there`.
func _set_line(next: Array[String], placed := -1, there := Vector2.ZERO, remember := true) -> void:
	var before := page.line.duplicate()
	var reading := SpellLine.read(next)
	# Marks that were there keep their squares, so that they slide to their new places.
	var spare := _tiles.duplicate()
	var came: Tile = null
	if placed >= 0:
		came = spare.pop_at(_from) if _from >= 0 else Tile.new(next[placed], there, 1.25)
		came.at = there
	var kept: Array[String] = []
	var tiles: Array[Tile] = []
	var why := ""
	var inks := -1
	for place in next.size():
		var tile := came if place == placed else _taken_from(spare, next[place])
		if tile == null:
			tile = Tile.new(next[place], _slots[mini(place, _slots.size() - 1)], 1.2)
		if reading.idle.has(place):
			_slide_back(tile.id, tile.at)
			if why == "" or place == placed:
				why = SpellLine.why_idle(next, place)
			continue
		if place == placed and SpellLine.MORES.has(tile.id):
			inks = kept.size()
		kept.append(tile.id)
		tiles.append(tile)
	for tile: Tile in spare:
		_slide_back(tile.id, tile.at)
	_tiles = tiles
	page.line = kept
	if kept != before:
		if remember:
			page.past.append(before)
		_inking = inks
		_inked = 0.0 if inks >= 0 else 1.0
	_under = 1.0 if page.is_finished() else 0.0
	_lay_out_if_grown()
	changed.emit()
	if why:
		hint.emit(why)
	queue_redraw()


## The first of these that is this mark, taken out of them.
static func _taken_from(tiles: Array, id: String) -> Tile:
	for n in tiles.size():
		if (tiles[n] as Tile).id == id:
			return tiles.pop_at(n)
	return null


## A line with more marks than there are places keeps them, so there have to be slots.
func _lay_out_if_grown() -> void:
	if _slots.size() != places():
		var held := _tiles
		lay_out()
		for n in mini(held.size(), _tiles.size()):
			_tiles[n] = held[n]


func _full() -> String:
	return "The line is full. Drag a mark off it to make room."


# --- Carrying ----------------------------------------------------------------------------

func carrying() -> bool:
	return _carried != ""


func lift(id: String, there: Vector2) -> bool:
	if carrying() or _finishing:
		return false
	_carried = id
	_from = -1
	carry(there)
	return true


func touch_down(there: Vector2) -> void:
	_touched_at = there
	_touched = -1
	if _finishing or carrying():
		return
	for n in _tiles.size():
		if Rect2(_tiles[n].at - Vector2.ONE * _side / 2.0, Vector2.ONE * _side).grow(GAP / 2.0).has_point(there - global_position):
			_touched = n


func touch_move(there: Vector2) -> void:
	if _touched >= 0 and there.distance_to(_touched_at) > DRAG:
		if _touched == 0 and _tiles.size() > 1:
			hint.emit("How it goes stays first. Put another on it to change it.")
		else:
			_carried = _tiles[_touched].id
			_from = _touched
		_touched = -1
	carry(there)


func touch_up(there: Vector2) -> void:
	var by := there - _touched_at
	if carrying():
		carry(there)
		let_go()
	elif _touched >= 0 and _touched < _tiles.size():
		var facts := LineMarks.facts(_tiles[_touched].id)
		hint.emit("%s. %s. Drag it off the line to take it away." % [facts.name, facts.does])
	elif absf(by.x) > SWEEP and absf(by.x) > absf(by.y) * 1.6:
		swept.emit(-1 if by.x > 0.0 else 1)
	_touched = -1


func carry(there: Vector2) -> void:
	if not carrying():
		return
	_hand = there - global_position + LIFT
	_goes = _place_for(_hand)
	tried.emit()
	queue_redraw()


func let_go() -> void:
	if not carrying():
		return
	var id := _carried
	var goes := _goes
	if goes >= 0:
		var next := _would_be()
		_carried = ""
		_set_line(next, goes, _hand)
	elif _from >= 0:
		# It was taken off the line.
		var next := _base()
		var tile: Tile = _tiles.pop_at(_from)
		_carried = ""
		_slide_back(tile.id, _hand)
		_set_line(next)
	else:
		_carried = ""
		_slide_back(id, _hand)
		if whole.has_point(_hand):
			var base := page.line
			var alone: Array[String] = [id]
			hint.emit(SpellLine.why_idle(alone, 0) if base.is_empty() else _full())
		tried.emit()
	_from = -1
	_goes = -1
	queue_redraw()


## The line without what was taken from it to be carried.
func _base() -> Array[String]:
	var base := page.line.duplicate()
	if _from >= 0:
		base.remove_at(_from)
	return base


func _would_be() -> Array[String]:
	var next := _base()
	if _goes < 0:
		return next
	if _swaps():
		next[0] = _carried
	else:
		next.insert(_goes, _carried)
	return next


## A how that is carried takes the place of the one that is there.
func _swaps() -> bool:
	var base := _base()
	return _goes == 0 and SpellLine.HOWS.has(_carried) and not base.is_empty() and SpellLine.HOWS.has(base[0])


## The place that the carried mark would take with the finger here, or -1.
func _place_for(hand: Vector2) -> int:
	if not whole.has_point(hand):
		return -1
	var base := _base()
	if SpellLine.HOWS.has(_carried):
		return 0
	if base.is_empty() or not SpellLine.HOWS.has(base[0]) or base.size() >= places():
		return -1
	var place := base.size()
	var least := INF
	for n in range(1, base.size() + 1):
		var off := _slots[n] - hand
		if absf(off.y) < _side / 2.0 + NEAR and absf(off.x) < least:
			least = absf(off.x)
			place = n
	if least == INF and _from >= 0:
		return -1
	return place


## Whether it would change anything there.
func _fits() -> bool:
	return _goes >= 0 and not SpellLine.read(_would_be()).idle.has(_goes)


func _home(id: String) -> Vector2:
	return (home_of.call(id) as Vector2) - global_position if home_of.is_valid() else Vector2(-size.x / 2.0, size.y / 2.0)


func _slide_back(id: String, from: Vector2) -> void:
	_sliding.append({id = id, from = from, to = _home(id), gone = 0.0})


# --- Moving ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var moving := false
	# Marks on the line move aside for the one that is carried over them.
	var swaps := _swaps()
	var slot := 0
	for n in _tiles.size():
		var tile := _tiles[n]
		if n == _from and carrying():
			continue
		if _goes >= 0 and not swaps and slot == _goes:
			slot += 1
		var to := _slots[mini(slot, _slots.size() - 1)]
		slot += 1
		if not tile.at.is_equal_approx(to) or tile.grown != 1.0:
			tile.at = to if tile.at.distance_to(to) < 0.5 else tile.at.lerp(to, 1.0 - exp(-delta * 20.0))
			tile.grown = move_toward(tile.grown, 1.0, delta * 1.8)
			moving = true
	for one in _sliding:
		one.gone += delta / SLIDES_IN
		moving = true
	_sliding = _sliding.filter(func(one: Dictionary) -> bool: return one.gone < 1.0)
	var writing := _finishing or _inked < 1.0
	if _inked < 1.0:
		_inked = minf(_inked + delta / BRACKETS_IN, 1.0)
	if _finishing:
		_under = minf(_under + delta / UNDERLINES_IN, 1.0)
		if _under >= 1.0:
			_finishing = false
			page.finish()
			finished.emit()
	var shows := 1.0 if writing else 0.0
	if _quill != shows:
		_quill = move_toward(_quill, shows, delta * 5.0)
		moving = true
	if moving or writing:
		queue_redraw()
		_above.queue_redraw()


# --- Drawing -----------------------------------------------------------------------------

func _draw() -> void:
	var half := Vector2.ONE * _side / 2.0
	var round_by := _side * 0.13
	var shown := line()
	# The places, and the short lines that join them.
	for n in _slots.size():
		var is_filled := n < shown.size()
		if n % _in_a_row > 0:
			var joined := Color(EDGE, 0.9 if is_filled else 0.35)
			draw_line(_slots[n - 1] + Vector2(_side / 2.0, 0), _slots[n] - Vector2(_side / 2.0, 0), joined, 2.0)
		if n == _goes and _fits() and not _swaps():
			_dashed(Rect2(_slots[n] - half, half * 2.0), round_by, Color(BookPrint.RED, 0.95), 2.6)
		elif not is_filled or n == _goes:
			_dashed(Rect2(_slots[n] - half, half * 2.0), round_by, Color(EDGE, 0.55), 2.0)
	# The marks on them.
	for n in _tiles.size():
		if n == _from and carrying():
			continue
		var tile := _tiles[n]
		var fades := 0.4 if n == 0 and _swaps() and _fits() else 1.0
		_draw_tile(self, tile.id, tile.at, tile.grown, fades)
		BookPrint.line(self, LineMarks.title(tile.id), tile.at + Vector2(-_side / 2.0 - GAP / 2.0, _side / 2.0 + 17.0), _side + GAP, 21, Color(BookPrint.BLACK, fades))
	_draw_brackets(SpellLine.read(shown))
	if _under > 0.0:
		_pen_to(_ink(_underline(), BookPrint.BLACK, _under), _finishing)
	BookPrint.line(self, str(number), Vector2(0, size.y - 13.0), size.x, 18, Color(BookPrint.BLACK, 0.62))
	# What stands under the sentence, and the picture of what the line makes.
	var words := words_room()
	var foot := words.end.y + 12.0
	BookPrint.line(self, "the page reads out what your line will do", Vector2(0, foot), size.x, 17, Color(BookPrint.BLACK, 0.6), BookPrint.HAND)
	var room := size.y - BookLeaf.FOOT - 10.0 - (foot + 16.0)
	if picture and room > 90.0:
		var wide := minf(room * picture.get_width() / picture.get_height(), size.x - 184.0)
		var frame := Rect2((size.x - wide) / 2.0, foot + 16.0, wide, wide * picture.get_height() / picture.get_width())
		draw_rect(frame, Color(EDGE, 0.8), false, 1.5)
		draw_texture_rect(picture, frame.grow(-6.0), false)
		draw_rect(frame.grow(-6.0), BookPrint.BLACK, false, 2.0)


func _draw_above() -> void:
	for one in _sliding:
		# It shrinks into the book as it gets there.
		var gone: float = ease(one.gone as float, -2.0)
		var at := (one.from as Vector2).lerp(one.to, gone)
		LineMarks.draw(_above, one.id, at, LineMarks.reach(one.id, _side) * lerpf(1.0, 0.72, gone), 1.0 - smoothstep(0.75, 1.0, gone) * 0.65)
	if carrying():
		_draw_tile(_above, _carried, _hand, 1.12, 1.0 if _fits() else 0.45, true)
	if _quill > 0.0:
		BookPrint.feather(_above, _pen, _quill)


## A mark on its square of paper.
func _draw_tile(on: CanvasItem, id: String, at: Vector2, grown: float, strong: float, lifted := false) -> void:
	var half := Vector2.ONE * _side / 2.0 * grown
	var box := StyleBoxFlat.new()
	box.bg_color = Color(PAPER, strong)
	box.border_color = Color(EDGE, strong)
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(_side * 0.13 * grown))
	box.anti_aliasing = true
	if lifted:
		box.shadow_color = Color(0.1, 0.06, 0.03, 0.3 * strong)
		box.shadow_size = 7
		box.shadow_offset = Vector2(0, 5)
	on.draw_style_box(box, Rect2(at - half, half * 2.0))
	LineMarks.draw(on, id, at, LineMarks.reach(id, _side) * grown, strong, BookPrint.BLACK, PAPER)


## A square with round corners, in dashes.
func _dashed(square: Rect2, corner: float, color: Color, wide: float) -> void:
	var from := square.position
	var to := square.end
	for side: Array in [[Vector2(from.x + corner, from.y), Vector2(to.x - corner, from.y)], [Vector2(to.x, from.y + corner), Vector2(to.x, to.y - corner)], [Vector2(to.x - corner, to.y), Vector2(from.x + corner, to.y)], [Vector2(from.x, to.y - corner), Vector2(from.x, from.y + corner)]]:
		draw_dashed_line(side[0], side[1], color, wide, 7.0, true, true)
	for n in 4:
		var middle := Vector2(to.x - corner if n in [0, 1] else from.x + corner, to.y - corner if n in [1, 2] else from.y + corner)
		draw_arc(middle, corner, PI / 2.0 * (n - 1), PI / 2.0 * n, 6, color, wide, true)


## Every bracket of a line: the quill's line from over the first mark that a more
## changes to the more itself. One that begins inside another stands higher.
func _draw_brackets(reading: SpellLine) -> void:
	var faint := 0.4 if carrying() else 1.0
	for n in reading.brackets.size():
		var bracket := reading.brackets[n]
		var level := 0
		for earlier in reading.brackets.slice(0, n):
			if earlier.at >= bracket.from:
				level += 1
		var is_new: bool = not carrying() and bracket.at == _inking
		var much := _inked if is_new else 1.0
		var tip := _ink(_bracket(bracket, mini(level, LEVELS - 1)), BookPrint.PAPER.lerp(BookPrint.BLACK, faint), much)
		if is_new and much < 1.0:
			_pen_to(tip, true)


## Even lines of ink, as far as the quill has got with them. Returns where that is.
func _ink(lines: Array[PackedVector2Array], color: Color, much: float) -> Vector2:
	var left := 0.0
	for path in lines:
		for n in range(1, path.size()):
			left += path[n - 1].distance_to(path[n])
	left *= much
	var tip := lines[0][0]
	for path in lines:
		var drawn := PackedVector2Array([path[0]])
		for n in range(1, path.size()):
			var step := path[n - 1].distance_to(path[n])
			if left <= 0.0:
				break
			tip = path[n - 1].lerp(path[n], minf(left / maxf(step, 0.001), 1.0))
			drawn.append(tip)
			left -= step
		if drawn.size() > 1:
			draw_polyline(drawn, color, INK, true)
			for corner in drawn:
				draw_circle(corner, INK / 2.0, color, true, -1.0, true)
	return tip


## Where the pen is, for the feather and for the detective's hand.
func _pen_to(tip: Vector2, is_writing: bool) -> void:
	if is_writing:
		_pen = tip


func _bracket(bracket: Dictionary, level: int) -> Array[PackedVector2Array]:
	var from: int = bracket.from
	var at: int = bracket.at
	var high := _side / 2.0 + BRACKET + STEP * level
	var left := _slots[from] + Vector2(-_side / 2.0 + 7.0 + level * 4.0, -_side / 2.0 - 3.0)
	var right := _slots[at] + Vector2(0, -_side / 2.0 - 3.0)
	@warning_ignore("integer_division")
	if from / _in_a_row == at / _in_a_row:
		return [PackedVector2Array([left, Vector2(left.x, _slots[from].y - high), Vector2(right.x, _slots[at].y - high), right])]
	# It goes on over the next row.
	var row_end := size.x - SIDE + 6.0
	return [PackedVector2Array([left, Vector2(left.x, _slots[from].y - high), Vector2(row_end, _slots[from].y - high)]), PackedVector2Array([Vector2(SIDE - 6.0, _slots[at].y - high), Vector2(right.x, _slots[at].y - high), right])]


## The line that the quill draws under it all when the page is done, with a curl at the
## end.
func _underline() -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	var many := page.line.size()
	for first in range(0, many, _in_a_row):
		var last := mini(first + _in_a_row, many) - 1
		var low := _slots[first].y + _side / 2.0 + NAMES + 1.0
		var from := Vector2(_slots[first].x - _side / 2.0, low)
		var to := Vector2(_slots[last].x + _side / 2.0, low)
		var stroke := PackedVector2Array([from, to])
		if last == many - 1:
			stroke.append_array([to + Vector2(9, -5), to + Vector2(5, -11), to + Vector2(-3, -7), to + Vector2(4, 4)])
		lines.append(stroke)
	return lines
