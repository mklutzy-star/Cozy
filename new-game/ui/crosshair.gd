class_name Crosshair
extends Control
## The mark in the middle of the screen. It opens into a ring round whatever
## would be taken, and names it.

const GOLD := Color("ffd35c")
const CHARGE_WIDE := 36.0

var color := Hud.CREAM
var words := ""
## True when a press would do something to what it points at.
var on := false
## How far a blow is charged up, from 0 to 1. It fills a ring.
var charge := 0.0: set = _set_charge

var _open := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func show_target(name_of_it: String, active: bool, tint := Hud.CREAM) -> void:
	if words != name_of_it or on != active or color != tint:
		words = name_of_it
		on = active
		color = tint
		queue_redraw()


func _set_charge(value: float) -> void:
	if charge != value:
		charge = value
		queue_redraw()


func _process(delta: float) -> void:
	var goal := 1.0 if on else 0.0
	if _open != goal:
		_open = move_toward(_open, goal, delta * 8.0)
		queue_redraw()


func _draw() -> void:
	var tint := color if on else Color(Hud.CREAM, 0.8)
	for pass_no in 2:
		# Dark first, so it shows against both snow-white walls and black doors.
		var ink := Color(Hud.INK, 0.75) if pass_no == 0 else tint
		var fat := 3.0 if pass_no == 0 else 0.0
		draw_circle(Vector2.ZERO, 2.6 + fat / 2.0, ink)
		for n in 4:
			var out := Vector2.RIGHT.rotated(TAU * n / 4.0)
			var near := lerpf(9.0, 20.0, _open)
			draw_line(out * (near - fat / 2.0), out * (near + 8.0 + fat / 2.0), ink, 2.5 + fat)
		if _open > 0.0:
			draw_arc(Vector2.ZERO, 20.0, 0, TAU, 36, Color(ink, ink.a * _open), 2.5 + fat, true)
		if charge > 0.0:
			var full := charge >= 1.0
			draw_arc(Vector2.ZERO, CHARGE_WIDE, -PI / 2.0, TAU * charge - PI / 2.0, 48, ink if pass_no == 0 else (GOLD if full else Hud.CREAM), (6.0 if full else 4.5) + fat, true)
	if words:
		var wide := Hud.font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var at := Vector2(-wide / 2.0, 54)
		draw_string_outline(Hud.font(), at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 8, Hud.INK)
		draw_string(Hud.font(), at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Hud.CREAM)
