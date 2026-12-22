class_name WaterBall
extends Node3D
## Water that has been called together: a wobbling ball that hangs in the air,
## twice as wide as its litres would really be.

var litres := 3.0

var _ball := MeshInstance3D.new()
var _skin := ShaderMaterial.new()
var _stream := MeshInstance3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_skin.shader = load("res://matter/blob.gdshader")
	var round_shape := SphereMesh.new()
	round_shape.radius = 1.0
	round_shape.height = 2.0
	round_shape.radial_segments = 14
	round_shape.rings = 8
	_ball.mesh = round_shape
	_ball.material_override = _skin
	_ball.scale = Vector3.ONE * 0.01
	add_child(_ball)
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 0.7
	tube.height = 1.0
	tube.radial_segments = 8
	tube.rings = 6
	_stream.mesh = tube
	_stream.material_override = _skin
	_stream.visible = false
	add_child(_stream)
	for part in [_ball, _stream]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Its radius with this many litres in it.
static func size(of: float) -> float:
	return pow(of / 1000.0 * 0.75 / PI, 1.0 / 3.0) * 2.0


## Threads of water wind up from the ground and run together.
func gather(from: Vector3, seconds: float) -> void:
	var words: Dictionary = SpellBook.SPELLS.water
	for n in 7:
		_climb(from, TAU * n / 7.0, words.color if n % 2 else words.pale, seconds * randf_range(0.55, 0.8), seconds * 0.05 * n)
	get_parent().add_child(Shapes.gathering(global_position, words.pale, 30, 0.8, seconds * 0.9))
	var swell := create_tween()
	swell.tween_property(_ball, "scale", Vector3.ONE * size(litres), seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(seconds * 0.2)
	await swell.finished


## Runs down into a vessel in a stream, as fast as the vessel fills.
func pour_into(thing: Thing, seconds: float) -> void:
	var before := thing.litres
	var all := litres
	_reach_between(global_position, global_position, 0.03)
	_stream.visible = true
	var run := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	run.tween_method(func(t: float) -> void:
		if not is_instance_valid(thing) or not thing.is_seen():
			return
		thing.set_water(before + all * smoothstep(0.08, 1.0, t))
		_ball.scale = Vector3.ONE * size(maxf(all * (1.0 - t), 0.002)) * Vector3(1.0, 1.0 + 0.25 * sin(t * PI), 1.0)
		var top := global_position + Vector3.DOWN * _ball.scale.y * 0.7
		var bottom := thing.look.global_position + Vector3.UP * lerpf(thing.facts.water[0], thing.facts.water[2], thing.litres / float(thing.facts.litres))
		# The stream drops to the vessel first, and its tail follows at the end.
		bottom = top.lerp(bottom, smoothstep(0.0, 0.12, t))
		top = top.lerp(bottom, smoothstep(0.9, 1.0, t))
		_reach_between(top, bottom, 0.032 * (1.0 - 0.4 * t)), 0.0, 1.0, seconds)
	await run.finished


## Drops all at once. It lands as real water.
func fall(to: Vector3) -> void:
	var from := global_position
	var time := sqrt(maxf(from.y - to.y, 0.05) * 2.0 / 9.8)
	var drop := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	drop.tween_method(func(t: float) -> void:
		global_position = from.lerp(to, t * t)
		_ball.scale = Vector3.ONE * size(litres) * Vector3(1.0 - 0.2 * t, 1.0 + 0.4 * t, 1.0 - 0.2 * t), 0.0, 1.0, time)
	await drop.finished


func _reach_between(top: Vector3, bottom: Vector3, wide: float) -> void:
	_stream.global_position = (top + bottom) / 2.0
	_stream.scale = Vector3(wide, maxf(top.y - bottom.y, 0.01), wide)


## One thread: a drop with a tail that spirals up into the ball.
func _climb(from: Vector3, start: float, color: Color, seconds: float, after: float) -> void:
	var drop := MeshInstance3D.new()
	drop.mesh = _ball.mesh
	drop.material_override = _skin
	drop.scale = Vector3.ONE * 0.034
	drop.position = from
	drop.visible = false
	drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drop.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_parent().add_child(drop)
	drop.add_child(Shapes.trail([Color("f4fcff"), color, Color("6cbfe4"), Color("3f7fc0")], 0.09, 0.3))
	var goal := global_position
	var rise := drop.create_tween()
	rise.tween_interval(after + 0.01)
	rise.tween_callback(drop.show)
	rise.tween_method(func(t: float) -> void:
		var wide := lerpf(0.62, 0.0, t * t)
		var turn := start + t * 6.0
		drop.global_position = from.lerp(goal, pow(t, 1.4)) + Vector3(cos(turn), 0, sin(turn)) * wide + Vector3.UP * 0.05, 0.0, 1.0, seconds)
	rise.tween_callback(drop.hide)
	rise.tween_interval(0.35)
	rise.tween_callback(drop.queue_free)
