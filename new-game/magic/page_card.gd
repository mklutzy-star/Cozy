class_name PageCard
extends TouchZone
## An element or a symbol on the book's left page. It can be dragged across to the
## other page, or tapped to go there by itself.

signal chosen(id: String)
signal lifted(id: String, at: Vector2)
signal dragged(at: Vector2)
signal dropped(at: Vector2)

## A finger that moves this far is dragging.
const DRAG := 14.0

var id := ""
## How many of it are on the page.
var count := 0: set = _set_count

var _wash: TextureRect
var _from := Vector2.ZERO
var _pressed := false
var _dragging := false


func _init(its_id := "fire") -> void:
	super()
	id = its_id
	if PageMarks.is_element(id):
		_wash = BookPrint.wash(36.0)
		_wash.use_parent_material = false
		add_child(_wash)
		_wash.self_modulate = Color(PageMarks.color(id, "wash"), 0.34)


func _set_count(value: int) -> void:
	if value == count:
		return
	count = value
	if _wash:
		_wash.self_modulate.a = 0.95 if count else 0.34
	queue_redraw()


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


func _draw() -> void:
	var facts := PageMarks.facts(id)
	var large := 1.18 if _pressed else 1.0
	var middle := Vector2(size.x / 2.0, size.y * (0.38 if _wash else 0.3))
	if _wash:
		_wash.position = middle - _wash.size / 2.0
		BookPrint.strokes(self, PageMarks.strokes(id), middle, 23.0 * large, BookPrint.BLACK, 4.2 * large)
	else:
		BookPrint.strokes(self, PageMarks.strokes(id), middle, 18.0 * large, BookPrint.RED, 3.8 * large)
	var line := middle.y + (41.0 if _wash else 33.0)
	BookPrint.line(self, facts.name, Vector2(0, line), size.x, 21 if _wash else 20)
	if not _wash:
		BookPrint.line(self, facts.does, Vector2(0, line + 16.0), size.x, 15, Color(BookPrint.BLACK, 0.8), BookPrint.HAND)
	if count > 0:
		BookPrint.line(self, "×%d" % count, middle + Vector2(31.0, -18.0) if _wash else middle + Vector2(23.0, -12.0), 34, 19, BookPrint.RED if _wash else BookPrint.BLACK, BookPrint.TYPE, HORIZONTAL_ALIGNMENT_LEFT)
