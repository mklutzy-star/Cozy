class_name InkGlass
extends Control
## A round glass let into the book, with the inks of the spell swirling in it.

const BRASS := Color("c7a357")

var _inks := ColorRect.new()
var _paint := ShaderMaterial.new()
var _rim := Control.new()
var _shares: PackedFloat32Array = [0, 0, 0, 0, 0, 0, 0, 0]
var _goal: PackedFloat32Array = [0, 0, 0, 0, 0, 0, 0, 0]


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_paint.shader = preload("res://magic/book/ink_glass.gdshader")
	var inks := PackedColorArray()
	var pale := PackedColorArray()
	for id in Ball.ELEMENTS:
		inks.append(PageMarks.color(id))
		pale.append(PageMarks.color(id, "pale"))
	_paint.set_shader_parameter("inks", inks)
	_paint.set_shader_parameter("pale", pale)
	_paint.set_shader_parameter("shares", _shares)
	_inks.material = _paint
	for part: Control in [_inks, _rim]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
		part.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(part)
	_rim.draw.connect(_draw_rim)


## Every element gets as much of the glass as there is of it.
func show_for(ball: Ball) -> void:
	for n in Ball.ELEMENTS.size():
		_goal[n] = float(ball.much(Ball.ELEMENTS[n])) / maxi(ball.count(), 1)


func _process(delta: float) -> void:
	if _shares == _goal:
		return
	for n in _shares.size():
		_shares[n] = move_toward(_shares[n], _goal[n], delta * 1.6)
	_paint.set_shader_parameter("shares", _shares)


func _draw_rim() -> void:
	var middle := size / 2.0
	var out := middle.x
	_rim.draw_arc(middle + Vector2(2, 4), out + 5.0, 0, TAU, 64, Color(0, 0, 0, 0.3), 14.0, true)
	_rim.draw_arc(middle, out + 4.0, 0, TAU, 64, Color("4a3517"), 17.0, true)
	# The brass is lit from the upper left.
	for n in 32:
		var from := TAU * n / 32.0
		var light := 0.5 + 0.5 * cos(from + TAU / 64.0 - deg_to_rad(225.0))
		_rim.draw_arc(middle, out + 4.0, from, from + TAU / 31.0, 4, Color("7d6231").lerp(Color("f0d68e"), light * light), 12.0, true)
	_rim.draw_arc(middle, out + 4.0, 0, TAU, 64, BRASS, 5.0, true)
	for n in 8:
		var at := middle + Vector2.from_angle(TAU * (n + 0.5) / 8.0) * (out + 4.0)
		_rim.draw_circle(at, 3.4, Color("6b5226"), true, -1.0, true)
		_rim.draw_circle(at - Vector2(0.8, 0.8), 1.7, Color("f0d68e"), true, -1.0, true)
	# Light on the glass.
	_rim.draw_arc(middle, out * 0.84, deg_to_rad(198.0), deg_to_rad(248.0), 16, Color(1, 1, 1, 0.42), 6.0, true)
	_rim.draw_arc(middle, out * 0.84, deg_to_rad(256.0), deg_to_rad(263.0), 6, Color(1, 1, 1, 0.42), 6.0, true)
