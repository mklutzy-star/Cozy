class_name TowerClock
extends Node
## Turns the church clock: its two hands outside, and the wheels and pendulum
## in the clock room. Child of the church grounds model.

## Hours since midnight. Set it from the game's own time once there is one.
@export_range(0.0, 24.0) var hours := 9.0
## How many clock minutes pass in one real second.
@export var minutes_per_second := 1.0 / 60.0

const PENDULUM_SWING := deg_to_rad(5.0)
## A 1.45 m pendulum swings there and back in about 2.4 seconds.
const PENDULUM_PERIOD := 2.4

var _swing := 0.0

@onready var _hour_hand := _part("ClockHourHand")
@onready var _minute_hand := _part("ClockMinuteHand")
@onready var _pendulum := _part("ClockPendulum")
@onready var _great := _part("ClockGreatWheel")
@onready var _second := _part("ClockSecondWheel")
@onready var _escape := _part("ClockEscapeWheel")


func _process(delta: float) -> void:
	hours = fposmod(hours + delta * minutes_per_second / 60.0, 24.0)
	# Seen from outside, clockwise is a negative turn.
	_hour_hand.rotation.z = -TAU * fposmod(hours, 12.0) / 12.0
	_minute_hand.rotation.z = -TAU * fposmod(hours, 1.0)

	_swing = fposmod(_swing + delta / PENDULUM_PERIOD, 60.0)
	_pendulum.rotation.z = PENDULUM_SWING * sin(TAU * _swing)
	# The escape wheel moves on one tooth of twelve with each full swing.
	var tooth := floorf(_swing) + smoothstep(0.0, 0.15, fposmod(_swing, 1.0))
	_escape.rotation.z = TAU * tooth / 12.0
	_second.rotation.z = -TAU * _swing / 30.0
	_great.rotation.z = TAU * _swing / 60.0


func _part(part_name: String) -> Node3D:
	return get_parent().find_child(part_name, true, false) as Node3D
