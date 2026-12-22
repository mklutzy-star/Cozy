class_name RoundButton
extends TouchZone

signal pressed
signal released
## The finger that pressed it has moved, by this much.
signal slid(by: Vector2)

var text := "": set = _set_text
var down := false

var _finger := Vector2.ZERO


func _init(label := "", radius := 40.0) -> void:
	super()
	size = Vector2.ONE * radius * 2.0
	text = label


func _set_text(value: String) -> void:
	if text != value:
		text = value
		queue_redraw()


func touch_down(at: Vector2) -> void:
	down = true
	_finger = at
	queue_redraw()
	pressed.emit()


func touch_move(at: Vector2) -> void:
	slid.emit(at - _finger)
	_finger = at


## Where the finger on it is, or was.
func finger() -> Vector2:
	return _finger


func touch_up(at: Vector2) -> void:
	_finger = at
	down = false
	queue_redraw()
	released.emit()


func _draw() -> void:
	var middle := size / 2.0
	draw_circle(middle, middle.x, Hud.CREAM if down else Hud.NIGHT)
	draw_arc(middle, middle.x - 1.5, 0, TAU, 40, Color(Hud.CREAM, 0.5), 2.0, true)
	Hud.label(self, text, Vector2(0, middle.y), size.x, 19 if middle.x > 50 else 17, Hud.INK if down else Hud.CREAM)
