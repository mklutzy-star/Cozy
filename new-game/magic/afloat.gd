class_name Afloat
extends Ward
## A bubble round a thing, which weighs nothing in there. It hangs over land or
## water, and a push or a breath of wind sends it off. A fire inside goes out for
## want of air. Heat bursts it.

const STAYS := 45.0
## How high the bottom of it hangs.
const HANGS := 0.4

var thing: Thing
var spell: LastingSpell
var film := Film.new()

var _wide := 0.4
## The middle of the thing, from where it stands.
var _middle := Vector3.ZERO
var _ball := SphereShape3D.new()
var _shape := CollisionShape3D.new()
## What the bubble changes, as it was before.
var _before := {}
var _speed := Vector3.ZERO
var _time := 0.0
var _popped := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_middle = thing.mesh.mesh.get_aabb().get_center()
	_wide = thing.half_size() * 1.06 + 0.05
	skins.append(film.paint)
	add_child(film)
	film.blow_up(_wide, 0.9)
	_before = {collision_layer = thing.collision_layer, linear_damp = thing.linear_damp, angular_damp = thing.angular_damp, gravity_scale = thing.gravity_scale, can_sleep = thing.can_sleep}
	_before.area = thing.facts.area
	thing.afloat = self
	thing.collision_layer = Matter.BIG
	thing.linear_damp = 0.5
	thing.angular_damp = 1.5
	thing.gravity_scale = 0.0
	thing.can_sleep = false
	thing.sleeping = false
	thing.stuck = 0.0
	thing.uproot()
	thing.freeze = false
	thing.facts.area = PI * _wide * _wide * 0.5
	# It grows, so that it lifts itself off the ground and doesn't jump.
	_ball.radius = 0.04
	_shape.shape = _ball
	_shape.position = _middle
	thing.add_child(_shape)
	create_tween().tween_property(_ball, "radius", _wide, 0.8).set_trans(Tween.TRANS_SINE)
	if (thing.lit or thing.burning >= 0.0) and not thing.facts.has("sheltered"):
		Matter.current.puff(thing.flame_point(), Color("8b8783"), 0.12)
		thing.put_out()
	spell.join(self)
	spell.ended.connect(_pop)
	reset_physics_interpolation()


func burst() -> void:
	if is_instance_valid(spell):
		spell.part(self)
	_pop()


func _physics_process(delta: float) -> void:
	if Matter.current.paused or _popped or not is_instance_valid(spell):
		return
	if not is_instance_valid(thing) or not thing.is_inside_tree():
		burst()
		return
	_time += delta
	var at := thing.global_transform * _middle
	global_position = at
	film.wear(spell.left())
	film.trail_behind(thing.linear_velocity)
	var past: Array[RID] = [thing.get_rid()]
	var below := Matter.current.ray(at, at + Vector3.DOWN * 8.0, Matter.GROUND | Matter.BIG, past)
	var top: float = below.position.y if below else at.y - 8.0
	top = maxf(top, Matter.current.water_top(at))
	var rise := clampf((top + _wide + HANGS + 0.05 * sin(_time * 1.7) - at.y) * 4.0, -1.0, 1.5)
	var change := thing.linear_velocity - _speed
	if change.length() > 0.9 and _time > 1.0:
		touched(at - change.normalized() * _wide, clampf(change.length() * 0.25, 0.3, 1.0))
	thing.linear_velocity.y = lerpf(thing.linear_velocity.y, rise, minf(delta * 4.0, 1.0))
	if _time < 1.0:
		thing.linear_velocity = thing.linear_velocity.limit_length(2.0)
	_speed = thing.linear_velocity
	# It turns slowly, the right way up.
	var tip := thing.global_basis.y.cross(Vector3.UP)
	thing.angular_velocity = thing.angular_velocity.lerp(tip * 4.0 + Vector3.UP * 0.4, minf(delta * 3.0, 1.0))


func _pop() -> void:
	if _popped:
		return
	_popped = true
	film.pop()
	if is_instance_valid(_shape):
		_shape.queue_free()
	if is_instance_valid(thing):
		for what: String in _before:
			if what == "area":
				thing.facts.area = _before.area
			else:
				thing.set(what, _before[what])
		thing.afloat = null
	await get_tree().create_timer(1.2).timeout
	queue_free()
