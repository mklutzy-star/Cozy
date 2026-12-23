class_name MarkCard
extends TouchZone
## One of the thirteen marks on the book's left page. It can be dragged across to the
## line, or tapped to go there by itself.

signal chosen(id: String)
signal lifted(id: String, at: Vector2)
signal dragged(at: Vector2)
signal dropped(at: Vector2)

## A finger that moves this far is dragging.
const DRAG := 14.0
## Half the size of the sign of an element, and of the others.
const ELEMENT := 34.0
const OTHER := 29.0

var id := ""
## It would change nothing on the line as it is, so it is only faint.
var is_faint := false: set = _set_faint

var _from := Vector2.ZERO
var _pressed := false
var _dragging := false


func _init(its_id := "fire") -> void:
	super()
	id = its_id


func _set_faint(value: bool) -> void:
	if is_faint != value:
		is_faint = value
		queue_redraw()


## The middle of its sign, on the screen. Marks that slide back go there.
func sign_at() -> Vector2:
	return global_position + _middle()


func touch_down(at: Vector2) -> void:
	_from = at
	_dragging = false
	_press(true)


func touch_move(at: Vector2) -> void:
	if not _dragging and at.distance_to(_from) > DRAG:
		_dragging = true
		_press(false)
		lifted.emit(id, at)
	if _dragging:
		dragged.emit(at)


func touch_up(at: Vector2) -> void:
	_press(false)
	if _dragging:
		dropped.emit(at)
	elif get_global_rect().grow(12.0).has_point(at):
		chosen.emit(id)


func _press(down: bool) -> void:
	_pressed = down
	queue_redraw()


func _middle() -> Vector2:
	return Vector2(size.x / 2.0, 46.0)


func _draw() -> void:
	var is_element := LineMarks.is_element(id)
	var clear := 0.36 if is_faint else 1.0
	LineMarks.draw(self, id, _middle(), (ELEMENT if is_element else OTHER) * (1.15 if _pressed else 1.0), clear)
	BookPrint.line(self, LineMarks.title(id), Vector2(0, 101.0), size.x, 23, Color(BookPrint.BLACK, clear))
	if is_element:
		BookPrint.line(self, Seven.also(id), Vector2(0, 122.0), size.x, 16, Color(BookPrint.BLACK, 0.6 * clear), BookPrint.HAND)
