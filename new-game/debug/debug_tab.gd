class_name DebugTab
extends TouchZone
## A wide button with words on it.

signal tapped

var words := ""
var on := false


func _init(label := "") -> void:
	super()
	words = label
	size = Vector2(Hud.font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 28.0, 46)


func touch_down(_at: Vector2) -> void:
	tapped.emit()


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Hud.CREAM if on else Color(Hud.CREAM, 0.14)
	box.set_corner_radius_all(9)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	Hud.label(self, words, Vector2(0, size.y / 2.0), size.x, 18, Hud.INK if on else Hud.CREAM)
