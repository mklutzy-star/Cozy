extends WorldEnvironment
## What it looks like under water: green, dim and only a few metres of it, with
## the sun playing on the bed. It comes on when the camera goes below the sea or
## the tarn.

const SEA := Color("2f5a58")
const TARN := Color("3f4a34")
## How thick the water is, and how much sun gets through it.
const THICK := 0.15
const SUN := 0.45

@export var sun: DirectionalLight3D
@export var island: Island

var _dry := {}
var _under := false
var _level := 0.0
## Specks adrift in the water round the camera.
var _specks: CPUParticles3D


func _ready() -> void:
	for what: String in ["fog_light_color", "fog_density", "fog_sky_affect", "ambient_light_energy"]:
		_dry[what] = environment.get(what)
	_dry.sun = sun.light_energy
	_specks = Shapes.embers(1.0)
	_specks.amount = 70
	_specks.lifetime = 5.0
	_specks.preprocess = 5.0
	_specks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_specks.emission_box_extents = Vector3(5, 3, 5)
	_specks.initial_velocity_min = 0.02
	_specks.initial_velocity_max = 0.12
	_specks.gravity = Vector3(0, -0.01, 0)
	_specks.scale_amount_min = 0.01
	_specks.scale_amount_max = 0.024
	_specks.material_override.albedo_color = Color("a9c9b4")
	_specks.emitting = false
	_specks.visible = false
	add_child(_specks)


func _process(_delta: float) -> void:
	var eye := get_viewport().get_camera_3d().get_camera_transform().origin
	var level := Matter.current.water_top(eye)
	var under := eye.y < level
	if under:
		_specks.global_position = eye
	if under == _under and (level == _level or not under):
		return
	_under = under
	_level = level
	_specks.emitting = under
	_specks.visible = under
	island.light_the_bed(1.0 if under else 0.0)
	environment.fog_light_color = (TARN if level > 1.0 else SEA) if under else _dry.fog_light_color
	environment.fog_density = THICK if under else _dry.fog_density
	environment.fog_sky_affect = 1.0 if under else _dry.fog_sky_affect
	environment.ambient_light_energy = 0.8 if under else _dry.ambient_light_energy
	sun.light_energy = _dry.sun * SUN if under else _dry.sun
