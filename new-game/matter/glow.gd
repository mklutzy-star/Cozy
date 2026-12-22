class_name Glow
extends Node3D
## The light of a flame or a spell. There can be any number of these, but only the few
## that matter most to whoever is looking are lit, because the Compatibility renderer
## allows 8 lights on a mesh. Matter does the lighting.

## How many are lit at once.
const MOST := 4
## Seconds to go from dark to full, so that none of them pops up.
const FADES := 0.25

static var all: Array[Glow] = []


## One of the few that are lit, and what it is lit for.
class Lamp:
	extends OmniLight3D
	var on: Glow

	func _init() -> void:
		light_energy = 0.0
		visible = false
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


var color := Color("ffb066")
var energy := 1.3
var reach := 5.0
## A flame is never still.
var flickers := false

var _is_lit := false


func _init(its_color := Color("ffb066"), its_energy := 1.3, its_reach := 5.0) -> void:
	color = its_color
	energy = its_energy
	reach = its_reach


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


## The lamps that Matter keeps for this.
static func lamps() -> Array[Lamp]:
	var made: Array[Lamp] = []
	for n in MOST:
		made.append(Lamp.new())
	return made


## Gives the lamps to those that light up the most from where somebody is looking.
static func share_out(those: Array[Lamp], eye: Vector3) -> void:
	var worth: Dictionary[Glow, float] = {}
	for glow in all:
		if glow.is_visible_in_tree() and glow.energy > 0.01 and not Darkness.covers(glow.global_position):
			worth[glow] = glow.energy * glow.reach / (4.0 + eye.distance_to(glow.global_position)) * (1.25 if glow._is_lit else 1.0)
	var best := worth.keys()
	best.sort_custom(func(a: Glow, b: Glow) -> bool: return worth[a] > worth[b])
	best = best.slice(0, those.size())
	for lamp in those:
		if not is_instance_valid(lamp.on):
			lamp.on = null
		elif best.has(lamp.on):
			best.erase(lamp.on)
		else:
			lamp.on._is_lit = false
			lamp.on = null
	for lamp in those:
		if best and lamp.on == null and not lamp.visible:
			lamp.on = best.pop_front()
			lamp.on._is_lit = true


## Every frame: the lamps go where their flames are, and fade in or out.
static func follow(those: Array[Lamp], delta: float) -> void:
	var time := Time.get_ticks_msec() * 0.001
	for lamp in those:
		var goal := 0.0
		if is_instance_valid(lamp.on) and lamp.on.is_inside_tree():
			lamp.global_position = lamp.on.get_global_transform_interpolated().origin
			lamp.light_color = lamp.on.color
			lamp.omni_range = lamp.on.reach
			goal = lamp.on.energy
			if lamp.on.flickers:
				goal *= 1.0 + 0.15 * sin(time * 9.0 + lamp.get_index()) + 0.1 * sin(time * 23.0)
		lamp.light_energy = move_toward(lamp.light_energy, goal, delta / FADES * maxf(goal, 1.0))
		lamp.visible = lamp.light_energy > 0.005
