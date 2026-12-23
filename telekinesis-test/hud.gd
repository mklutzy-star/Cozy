extends Control
## Draws the touch controls. player.gd reads the touches.

@onready var player := $"../../Player"


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var soft := Color(0, 0, 0, 0.3)
	var clear := Color(1, 1, 1, 0.45)
	var walking: bool = player.stick_finger >= 0
	var at: Vector2 = player.stick_at if walking else player.stick_home()
	draw_circle(at, player.STICK_RADIUS, soft)
	draw_circle(at + player.stick * player.STICK_RADIUS, 36, clear)

	if player.held:
		_button(player.button_at(-1.0), "Nearer", player.depth_dir < 0)
		_button(player.button_at(1.0), "Farther", player.depth_dir > 0)
	else:
		_text(Vector2(size.x * 0.5, 40), "Drag an item to move it. Flick and let go to throw it.")


func _button(at: Vector2, label: String, down: bool) -> void:
	draw_circle(at, player.BUTTON_RADIUS, Color(1, 1, 1, 0.45) if down else Color(0, 0, 0, 0.3))
	_text(at + Vector2(0, 6), label)


func _text(at: Vector2, words: String) -> void:
	var font := get_theme_default_font()
	var left := at - Vector2(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x * 0.5, 0)
	draw_string_outline(font, left, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0, 0, 0, 0.6))
	draw_string(font, left, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
