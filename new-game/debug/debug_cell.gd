class_name DebugCell
extends TouchZone
## One thing in the debug menu: its picture and its name.

signal tapped

const SIZE := Vector2(113, 122)

var _title := ""
var _picture: Texture2D
var _down := false


func _init(title := "", picture: Texture2D = null) -> void:
	super()
	_title = title
	_picture = picture
	size = SIZE


func touch_down(_at: Vector2) -> void:
	_down = true
	queue_redraw()


func touch_up(at: Vector2) -> void:
	_down = false
	queue_redraw()
	if get_global_rect().grow(8.0).has_point(at):
		tapped.emit()


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Hud.CREAM, 0.35 if _down else 0.12)
	box.set_corner_radius_all(9)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	draw_texture_rect(_picture, Rect2(Vector2((size.x - 80.0) / 2.0, 6), Vector2(80, 80)), false)
	Hud.label(self, _title, Vector2(0, 103), size.x, 16, Hud.CREAM)
