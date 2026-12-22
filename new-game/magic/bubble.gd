class_name Bubble
extends Ward
## A bubble of air round the detective. The sea, wind, fire and loose things stay
## outside, so they can walk along the bottom of the harbour or the tarn. In the
## open air it lets them down gently from any height.

const STAYS := 45.0
const WIDE := 1.25
## How high its middle is above their feet.
const MIDDLE := 0.95
## The deepest bed it can stand, in metres above the sea.
const DEEPEST := -5.5
## The fastest it comes down, through air and through water.
const FALLS := 2.4
const SINKS := 1.4

var player: Player
var spell: LastingSpell
var wide := WIDE
## The skin of the spell that made it, if that has one. Otherwise it is a soap bubble.
var field: SpellField
var film := Film.new()

var _bubbles: CPUParticles3D
var _drop := 0.0
## How deep in water their feet are.
var _deep := 0.0
var _since_look := 0.0


## Blows it up from between the hands.
func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	collision_layer = Matter.SHELL
	var ball := SphereShape3D.new()
	ball.radius = wide
	var shape := CollisionShape3D.new()
	shape.shape = ball
	add_child(shape)
	add_child(film)
	film.visible = field == null
	if field:
		film.wide = wide
	else:
		skins.append(film.paint)
		film.blow_up(wide, 0.9)
		var hands := (player.model.right_hand.global_position + player.model.left_hand.global_position) / 2.0
		film.position = hands - global_position
		create_tween().tween_property(film, "position", Vector3.ZERO, 0.3).set_trans(Tween.TRANS_SINE)
	_bubbles = Shapes.sparks(Vector3(0, 0.15, 0), Color("e6f6fa"), 20, 0.3, 1.6, 0.036, -2.4)
	_bubbles.one_shot = false
	_bubbles.explosiveness = 0.0
	_bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	_bubbles.emission_sphere_radius = wide * 1.04
	_bubbles.emitting = false
	add_child(_bubbles)
	var before := player.bubble
	player.bubble = self
	if before:
		before.spell.stop()
	spell.join(self)
	spell.ended.connect(_pop)
	reset_physics_interpolation()


func _exit_tree() -> void:
	if player.bubble == self:
		player.bubble = null
		Matter.current.keep_dry(Vector3.ZERO, 0.0)


func touched(at: Vector3, force := 0.6) -> void:
	if is_instance_valid(field):
		field.touched(at, force)
	else:
		super(at, force)


## How fast they can walk in it. Water is hard to push aside.
func pace() -> float:
	return 1.0 - 0.35 * clampf(_deep / 1.5, 0.0, 1.0)


func _process(delta: float) -> void:
	super(delta)
	if player.bubble == self:
		Matter.current.keep_dry(get_global_transform_interpolated().origin, film.wide)


func _physics_process(delta: float) -> void:
	if Matter.current.paused or player.bubble != self:
		return
	global_position = player.global_position + Vector3.UP * MIDDLE
	film.wear(spell.left())
	film.trail_behind(player.velocity)
	var level := Matter.current.water_top(player.global_position)
	var deep := maxf(level - player.global_position.y, 0.0)
	if (deep > 0.35) != (_deep > 0.35):
		# In through the surface, or out of it.
		var at := Vector3(global_position.x, level if level > -100.0 else global_position.y - 0.6, global_position.z)
		var splash := Shapes.sparks(at, Color("e6f6fa"), 34, 2.6, 0.8, 0.045, 7.0)
		splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		splash.emission_ring_axis = Vector3.UP
		splash.emission_ring_radius = wide
		splash.emission_ring_inner_radius = wide * 0.9
		get_parent().add_child(splash)
	_deep = deep
	_bubbles.emitting = deep > 1.0
	_bubbles.lifetime = clampf(sqrt(maxf(deep - 1.3, 0.05)) * 1.1, 0.4, 2.0)
	_let_down()
	_keep_out()
	_since_look += delta
	if _since_look > 0.2:
		_since_look = 0.0
		# A fire that it covers goes out for want of air.
		for blaze in Matter.current.blazes:
			if blaze.is_burning() and blaze.global_position.distance_to(global_position) < wide:
				blaze.put_out()


## They come down no faster than a bubble would.
func _let_down() -> void:
	player.velocity.y = maxf(player.velocity.y, -(SINKS if _deep > 0.5 else FALLS))
	if player.is_on_floor():
		if _drop < -1.2:
			touched(global_position + Vector3.DOWN * wide, 1.0)
		_drop = 0.0
	else:
		_drop = player.velocity.y


## Shoves loose things aside, as far as their weight allows.
func _keep_out() -> void:
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or thing.freeze:
			continue
		var off := thing.middle() - global_position
		var inside := wide + thing.half_size() * 0.4 - off.length()
		if inside <= 0.0 or absf(off.y) > wide:
			continue
		var out := Vector3(off.x, maxf(off.y, 0.0) * 0.3, off.z).normalized()
		var want := maxf(player.velocity.dot(out), 0.0) + minf(inside * 6.0, 3.0)
		var short := want - thing.linear_velocity.dot(out)
		if short > 0.0:
			thing.sleeping = false
			thing.apply_central_impulse(out * minf(short * thing.mass, 2.5))
			if thing.mass > 0.02 and short > 0.8:
				touched(global_position + off.normalized() * wide, 0.35)


func _pop() -> void:
	var under := _deep > Player.WADING_DEPTH
	collision_layer = 0
	_bubbles.emitting = false
	if field == null:
		film.pop()
	if under:
		# The air rushes up.
		var rush := Shapes.sparks(Vector3.ZERO, Color("e6f6fa"), 60, 1.2, 1.4, 0.09, -4.0)
		rush.emission_sphere_radius = wide * 0.8
		add_child(rush)
	if player.bubble == self:
		player.bubble = null
		Matter.current.keep_dry(Vector3.ZERO, 0.0)
	await get_tree().create_timer(1.6).timeout
	queue_free()
