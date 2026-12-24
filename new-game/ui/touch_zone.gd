class_name TouchZone
extends Control
## Something on screen that can be touched. Hud sends it every finger that
## lands on it, so it works while another finger is on the walk stick.


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func touch_down(_at: Vector2) -> void:
	pass


func touch_move(_at: Vector2) -> void:
	pass


func touch_up(_at: Vector2) -> void:
	pass
