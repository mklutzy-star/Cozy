extends Control
## Draws the crosshair, the button and its wheel, the stick, and what a power would do. player.gd reads the touches.

const ICONS := preload("res://icons.svg") # one for each power, side by side
const LABELS: Array[String] = ["Grab\nmany", "Shield\nme", "Shield\ntarget", "Draw\nwall", "Return\nall", "Throw", "Shield\nit",
		"Orbit", "Suspend", "Pull\napart", "Throw\nall", "Crumple", "Rebuild", "All at\nonce", "Stop\norbit", "One by\none",
		"Fall on\narea", "Place", "Around\nme"]
const DARK := Color(0.08, 0.08, 0.1, 0.8)
const ARROW_DARK := Color(0.22, 0.23, 0.28, 0.85)
const FAINT := 0.35 # how much is left of a power that can't be used

@onready var player := $"../../Player"
@onready var mind := $"../../Player/Telekinesis"


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	_flash()
	if mind.trying >= 0 and mind.can(mind.trying):
		_lines(mind.preview(mind.trying))
		if mind.trying == mind.GRAB_MANY:
			for i in 48:
				draw_arc(mind.crosshair(), mind.circle, i * TAU / 48.0, (i + 0.6) * TAU / 48.0, 3, Color.WHITE, 3.0, true)
	if mind.drawing >= 0:
		var wall: bool = mind.drawing == mind.DRAW_WALL
		_text(Vector2(size.x * 0.5, 46), "Draw a line on the floor" if wall else "Tap the floor, or drag to make the area bigger")
		if wall:
			_wall()
		elif mind.drawn:
			_area()
	_crosshair()

	if player.Job.STICK in player.jobs.values():
		draw_circle(player.stick_at, player.STICK_RADIUS, Color(0, 0, 0, 0.3), true, -1.0, true)
		draw_circle(player.stick_at + player.stick * player.STICK_RADIUS, 36, Color(1, 1, 1, 0.45), true, -1.0, true)

	if player.wheel_open:
		_wheel(player.button())
	else:
		_button(player.button())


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


func _button(middle: Vector2) -> void:
	draw_circle(middle, player.BUTTON_RADIUS, DARK, true, -1.0, true)
	draw_circle(middle, player.BUTTON_RADIUS, Color.WHITE, false, 3.0, true)
	var usable: bool = mind.field or mind.drawing >= 0 or mind.aimed is RigidBody3D
	_text(middle, mind.tap_label(), Color(1, 1, 1, 1.0 if usable else FAINT))
	for i in 5:
		draw_circle(middle + _way(i) * (player.BUTTON_RADIUS + 16.0), 3.0, Color(1, 1, 1, 0.8), true, -1.0, true)


func _wheel(middle: Vector2) -> void:
	var powers: Array = player.shown()
	for i in 5:
		var picked: bool = mind.trying == powers[i]
		_slice(middle, _way(i), player.WHEEL_RADIUS, Color.WHITE if picked else DARK)
		var color := Color.BLACK if picked else Color.WHITE
		color.a = 1.0 if mind.can(powers[i]) else FAINT
		var label := LABELS[powers[i]]
		var at: Vector2 = middle + _way(i) * player.WHEEL_RADIUS * 0.71
		var up := 30.0 if "\n" in label else 19.0
		draw_texture_rect_region(ICONS, Rect2(at - Vector2(18, up + 18), Vector2(36, 36)), Rect2(powers[i] * 64, 0, 64, 64), color)
		_text(at + Vector2(0, 47 - up), label, color)
	if mind.pages().size() > 1:
		var on: bool = player.pick == player.ARROW
		var color := Color.BLACK if on else Color.WHITE
		_slice(middle, Vector2.DOWN, player.WHEEL_RADIUS * 0.9, Color.WHITE if on else ARROW_DARK)
		var at: Vector2 = middle + Vector2.DOWN * player.WHEEL_RADIUS * 0.6
		draw_polyline([at + Vector2(-15, 0), at + Vector2(15, 0), at + Vector2(4, -11)], color, 4.0, true)
		draw_line(at + Vector2(15, 0), at + Vector2(4, 11), color, 4.0, true)
		for i in 2:
			draw_circle(at + Vector2(-8 + 16 * i, 26), 4.0, color, player.page == i, -1.0 if player.page == i else 1.5, true)

	# The middle, where letting go does nothing, and the thumb.
	draw_circle(middle, player.BUTTON_RADIUS, Color(0, 0, 0, 0.3), true, -1.0, true)
	draw_circle(middle, player.BUTTON_RADIUS, Color.WHITE, false, 3.0, true)
	for finger: int in player.jobs:
		if player.jobs[finger] == player.Job.WHEEL:
			var thumb: Vector2 = middle + (player.fingers[finger] - middle).limit_length(60.0)
			draw_line(middle, thumb, Color(1, 1, 1, 0.7), 10.0, true)
			draw_circle(middle, 8.0, Color.WHITE, true, -1.0, true)
			draw_circle(thumb, 22.0, Color(0.7, 0.7, 0.72, 0.8), true, -1.0, true)
			draw_circle(thumb, 22.0, Color.WHITE, false, 3.0, true)


## The way a slice lies from the middle of the wheel: 0 is down-left, 4 is up-right.
func _way(i: int) -> Vector2:
	return Vector2.UP.rotated((i - 3) * TAU / 8.0)


func _slice(middle: Vector2, way: Vector2, far: float, color: Color) -> void:
	var near: float = player.BUTTON_RADIUS + 14.0
	var points := PackedVector2Array()
	for i in 13:
		points.append(middle + way.rotated((i / 6.0 - 1.0) * (TAU / 16.0 - 5.0 / far)) * far)
	for i in 13:
		points.append(middle + way.rotated((1.0 - i / 6.0) * (TAU / 16.0 - 5.0 / near)) * near)
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, color, 1.0, true) # smooth edges


## Dashed lines between pairs of points in the room.
func _lines(points: PackedVector3Array) -> void:
	for i in range(0, points.size(), 2):
		if not (player.camera.is_position_behind(points[i]) or player.camera.is_position_behind(points[i + 1])):
			var from: Vector2 = player.camera.unproject_position(points[i])
			var to: Vector2 = player.camera.unproject_position(points[i + 1])
			draw_dashed_line(from, to, Color(0, 0, 0, 0.35), 6.0, 14.0)
			draw_dashed_line(from, to, Color.WHITE, 3.0, 14.0)


func _on_screen(points: PackedVector3Array) -> PackedVector2Array:
	var found := PackedVector2Array()
	for point in points:
		if not player.camera.is_position_behind(point):
			found.append(player.camera.unproject_position(point))
	return found


## The wall being drawn, where it will stand on the floor.
func _wall() -> void:
	var points := _on_screen(mind.drawn)
	if points.size() > 1:
		draw_polyline(points, Color(0, 0, 0, 0.5), 9.0)
		draw_polyline(points, Color.WHITE, 4.0)


## The area being drawn, where the orbit will fall.
func _area() -> void:
	var points := _on_screen(mind.ring(mind.drawn[0], mind.area()))
	if points.size() > 2:
		draw_colored_polygon(points, Color(1, 1, 1, 0.2))
		points.append(points[0])
		draw_polyline(points, Color.WHITE, 4.0, true)


## Words centred on a point.
func _text(at: Vector2, words: String, color := Color.WHITE) -> void:
	var font := get_theme_default_font()
	var lines := words.split("\n")
	for i in lines.size():
		var wide := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var from := at + Vector2(-wide * 0.5, 7 + (i - (lines.size() - 1) * 0.5) * 21)
		if color.r > 0.5:
			draw_string_outline(font, from, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 6, Color(0, 0, 0, 0.6 * color.a))
		draw_string(font, from, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, color)
