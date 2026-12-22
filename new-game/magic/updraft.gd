class_name Updraft
extends Node3D
## A column of rising air. It carries the detective and anything light.

const WIDE := 1.1
const STAYS := 7.0
## The heaviest thing that it carries, in kilograms.
const LIFTS := 0.3

var tall := 5.0
var wide := WIDE
## How many times as much it can carry.
var strong := 1.0
var player: Player
var spell: LastingSpell

var _time := 0.0
var _since_ribbon := 1.0
var _shape := Whirl.new("air")


func _ready() -> void:
	if spell.manner:
		strong = spell.manner.strength
	_shape.tall = tall
	_shape.wide = wide
	_shape.torn = 1.12
	_shape.flecks = 40
	add_child(_shape)
	_shape.grow(0.0)
	add_child(Shapes.dust_ring(Vector3.UP * 0.1, _shape.tones[1], wide * 1.1, 16))
	spell.join(self)
	spell.ended.connect(queue_free)


func _physics_process(delta: float) -> void:
	if Matter.current.paused or not is_instance_valid(spell):
		return
	_time += delta
	_shape.grow(minf(_time / 0.4, spell.left() / 0.7))
	_since_ribbon += delta
	if _since_ribbon > 0.35 and spell.left() > 0.8:
		_since_ribbon = 0.0
		_add_ribbon()
	var way := player.global_position - global_position
	if Vector2(way.x, way.z).length() < wide and way.y > -0.6 and way.y < tall:
		# It weakens towards the top, so they hang there.
		player.lift(5.5 * clampf((tall - way.y) / 1.2, 0.0, 1.0) + 0.3)
	Matter.current.blow(global_position + Vector3.UP * 0.3, wide, global_position + Vector3.UP * 0.3, 6.0, spell.manner)
	for thing in Matter.current.things:
		if thing.is_inside_tree() and not thing.freeze and (thing.mass < LIFTS * strong or thing.afloat):
			var off := thing.global_position - global_position
			if Vector2(off.x, off.z).length() < wide and off.y < tall:
				thing.sleeping = false
				thing.apply_central_force(Vector3.UP * thing.mass * (9.8 + (3.0 - thing.linear_velocity.y) * 5.0))


func _add_ribbon() -> void:
	var lefts := PackedVector3Array()
	var rights := PackedVector3Array()
	var start := randf() * TAU
	for n in 31:
		var t := n / 30.0
		var out := Vector3(cos(start + t * 7.0), 0, sin(start + t * 7.0)) * wide * lerpf(0.9, 0.6, t)
		var half := 0.05 * sin(PI * t)
		lefts.append(out + Vector3.UP * (t * tall - half))
		rights.append(out + Vector3.UP * (t * tall + half))
	var ribbon := Shapes.ribbon(lefts, rights, Gust.COLOR)
	add_child(ribbon)
	Shapes.draw_along(ribbon, 1.0, 0.0, 0.35)
