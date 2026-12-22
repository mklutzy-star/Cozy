class_name Film
extends MeshInstance3D
## The skin of a soap bubble. It swells up, wobbles, goes dark as it wears thin,
## and pops.

const TONES: Array[Color] = [Color("ffc4e0"), Color("a8d9ff"), Color("ffffff")]

static var _ball: SphereMesh

var paint := ShaderMaterial.new()
## How far it is from the middle to the skin, in metres.
var wide := 1.0: set = _set_wide


func _init() -> void:
	if _ball == null:
		_ball = SphereMesh.new()
		_ball.radius = 1.0
		_ball.height = 2.0
		_ball.radial_segments = 30
		_ball.rings = 17
	mesh = _ball
	paint.shader = load("res://magic/film.gdshader")
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 1.0


func _set_wide(value: float) -> void:
	wide = value
	paint.set_shader_parameter("wide", value)


func blow_up(to: float, seconds: float) -> void:
	wide = 0.03
	create_tween().tween_property(self, "wide", to, seconds).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## The colours drain away over its last seconds.
func wear(left: float) -> void:
	var thin := clampf(1.0 - left / 6.0, 0.0, 1.0)
	paint.set_shader_parameter("thin", thin)
	paint.set_shader_parameter("wobble", 0.035 + 0.05 * thin)


## Trails behind when it moves this fast, in metres a second.
func trail_behind(speed: Vector3) -> void:
	paint.set_shader_parameter("lag", (speed * -0.035).limit_length(wide * 0.2))


## It tears open from one side and flies off as drops.
func pop(from := Vector3.UP) -> void:
	paint.set_shader_parameter("hole", from)
	var tear := create_tween()
	tear.tween_method(func(t: float) -> void: paint.set_shader_parameter("burst", t), 0.001, 1.0, 0.17)
	tear.tween_callback(hide)
	for tone in TONES:
		var drops := Shapes.sparks(Vector3.ZERO, tone, int(12 + 10 * wide), 0.9 + wide, 0.6, 0.034, 3.5)
		drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
		drops.emission_sphere_radius = wide
		drops.radial_accel_min = 3.0
		drops.radial_accel_max = 7.0
		add_child(drops)
