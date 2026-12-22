class_name SignCard
extends TouchZone
## One sign in the list beside the paper. Tapping it shows where to draw it.

signal chosen(sign_name: String)

const SIZE := Vector2(150, 72)
const MEANS := {"push": "sends it out", "part": "opens", "rise": "lifts"}

var sign_name := ""
var on := false


func _init(id := "push") -> void:
	super()
	sign_name = id
	size = SIZE


func touch_down(_at: Vector2) -> void:
	chosen.emit(sign_name)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("e8dfc8") if on else Color("d9cfb8", 0.9))
	if on:
		draw_rect(Rect2(Vector2.ZERO, size), Color("8a3a2a"), false, 5.0)
	var turn := PI / 2.0 if sign_name == "part" else 0.0
	for stroke in SignReader.model(sign_name).slice(0, 2 if sign_name == "part" else 1):
		var line := PackedVector2Array()
		for point in stroke:
			line.append(Vector2(30, 36) + (point.rotated(turn) + Vector2(0, 0.68)) * 170.0)
		draw_polyline(line, Color("8a3a2a"), 5.0, true)
	draw_string(Hud.font(), Vector2(58, 32), SignReader.NAMES[sign_name], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Hud.INK)
	draw_string(Hud.font(), Vector2(58, 54), MEANS[sign_name], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Hud.INK)
