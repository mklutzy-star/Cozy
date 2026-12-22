class_name SymbolCard
extends TouchZone
## A symbol in the book of marks. Tapped, it goes on the page to trace. It can also
## be dragged to a place of the player's choice. SignCard and ModifierCard print it.

signal chosen(card: SymbolCard)
signal lifted(card: SymbolCard, at: Vector2)
signal dragged(at: Vector2)
signal dropped(at: Vector2)

## A finger that moves this far is dragging.
const DRAG := 16.0

var id := ""
var _from := Vector2.ZERO
var _pressed := false
var _dragging := false


func _init(its_id := "push") -> void:
	super()
	id = its_id


func touch_down(at: Vector2) -> void:
	_from = at
	_pressed = true
	_dragging = false
	queue_redraw()


func touch_move(at: Vector2) -> void:
	if not _dragging and at.distance_to(_from) > DRAG:
		_dragging = true
		lifted.emit(self, at)
	if _dragging:
		dragged.emit(at)


func touch_up(at: Vector2) -> void:
	_pressed = false
	queue_redraw()
	if _dragging:
		dropped.emit(at)
	else:
		chosen.emit(self)
