extends Control
## Draws the crosshair, the touch controls and the wheel. player.gd reads the touches.

const POWERS: Array[String] = ["Throw", "Suspend", "Shield\nme", "Shield\ntarget", "Draw\nwall", "Pull\napart"]
const DARK := Color(0, 0, 0, 0.3)
const LIGHT := Color(1, 1, 1, 0.45)
const FAINT := Color(1, 1, 1, 0.35)

@onready var player := $"../../Player"
@onready var mind := $"../../Player/Telekinesis"


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	_flash()
	_crosshair()

	var walking: bool = player.Job.STICK in player.jobs.values()
	var at: Vector2 = player.stick_at if walking else player.stick_home()
	draw_circle(at, player.STICK_RADIUS, DARK)
	draw_circle(at + player.stick * player.STICK_RADIUS, 36, LIGHT)

	if mind.field:
		_button(player.depth_button(-1.0), "Nearer", mind.depth_dir < 0)
		_button(player.depth_button(1.0), "Farther", mind.depth_dir > 0)

	if mind.drawing:
		_text(Vector2(size.x * 0.5, 46), "Draw a line on the floor")
		_line()
	elif not mind.field:
		_text(Vector2(size.x * 0.5, 46), "Aim at an item and press Select, or tap it")

	if player.wheel_open:
		_wheel(player.wheel_button())
	else:
		_button(player.wheel_button(), "Powers")
		if mind.field:
			_button(player.select_button(), "Deselect")
		else:
			_button(player.select_button(), "Select", false, mind.aimed and mind.aimed.is_in_group("items"))


## The edges of the screen light up when a shot hits.
func _flash() -> void:
	var outer := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	var inner := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	var edge := Color(1, 1, 1, player.hurt * 0.5)
	var none := Color(1, 1, 1, 0)
	for i in 4:
		var j := (i + 1) % 4
		draw_polygon([outer[i], outer[j], outer[j] + inner[j] * 130.0, outer[i] + inner[i] * 130.0], [edge, edge, none, none])


## Four ticks round the middle of the screen, which close in on whatever they are on.
func _crosshair() -> void:
	var gap := 7.0 if mind.aimed else 13.0
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var from: Vector2 = mind.crosshair() + dir * gap
		draw_line(from - dir, from + dir * 11.0, Color(0, 0, 0, 0.6), 5.0)
		draw_line(from, from + dir * 10.0, Color.WHITE, 2.0)


func _wheel(middle: Vector2) -> void:
	for i in POWERS.size():
		var turn := i * TAU / POWERS.size()
		var slice := PackedVector2Array()
		for j in 13:
			slice.append(middle + Vector2.UP.rotated(turn + (j - 6) * 0.082) * player.WHEEL_RADIUS)
		for j in 13:
			slice.append(middle + Vector2.UP.rotated(turn + (6 - j) * 0.075) * (player.WHEEL_HUB + 4.0))
		draw_colored_polygon(slice, LIGHT if player.wheel_pick == i else Color(0, 0, 0, 0.55))
		_text(middle + Vector2.UP.rotated(turn) * 112.0, POWERS[i], Color.WHITE if mind.can(i) else FAINT)


## The wall being drawn, where it will stand on the floor.
func _line() -> void:
	var points := PackedVector2Array()
	for point: Vector3 in mind.line:
		if not player.camera.is_position_behind(point):
			points.append(player.camera.unproject_position(point))
	if points.size() > 1:
		draw_polyline(points, Color(0, 0, 0, 0.5), 9.0)
		draw_polyline(points, Color.WHITE, 4.0)


func _button(at: Vector2, label: String, down := false, usable := true) -> void:
	draw_circle(at, player.BUTTON_RADIUS, LIGHT if down else DARK)
	_text(at, label, Color.WHITE if usable else FAINT)


## Words centred on a point.
func _text(at: Vector2, words: String, color := Color.WHITE) -> void:
	var font := get_theme_default_font()
	var lines := words.split("\n")
	for i in lines.size():
		var wide := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var from := at + Vector2(-wide * 0.5, 6 + (i - (lines.size() - 1) * 0.5) * 21)
		draw_string_outline(font, from, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0, 0, 0, 0.6 * color.a))
		draw_string(font, from, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, color)
