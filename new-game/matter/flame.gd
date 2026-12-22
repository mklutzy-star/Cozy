class_name Flame
extends Node3D
## A flame of any size, with embers and smoke if it is big, and a warm light.

const LIGHT := Color("ffb066")
## The Compatibility renderer allows 8 lights on a mesh; keep well under it.
const MOST_LIGHTS := 4
## Flames taller than this have more than one tongue, and throw embers.
const BIG := 0.2

## Every flame that gives off heat.
static var all: Array[Flame] = []

static var _lights := 0
static var _sheet: QuadMesh

## Height in metres.
var tall := 0.06
var shines := true
## Some are only for show, and don't warm what is round them.
var warms := true
var skins: Array[ShaderMaterial] = []

var _light: OmniLight3D
var _time := randf() * 10.0


func _enter_tree() -> void:
	if warms:
		all.append(self)


func _ready() -> void:
	if _sheet == null:
		_sheet = QuadMesh.new()
		_sheet.size = Vector2(0.72, 1.0)
		_sheet.center_offset = Vector3(0, 0.5, 0)
	_add_tongue(Vector3.ZERO, 1.0)
	if not shines:
		return
	if tall > BIG:
		_add_tongue(Vector3(-0.22, 0, 0.06) * tall, 0.62)
		_add_tongue(Vector3(0.24, 0, -0.05) * tall, 0.52)
		add_child(Shapes.embers(tall))
		var smoke := Shapes.smoke(Vector3(0, tall * 1.05, 0), Color("5a5552"), 5, tall * 0.42, tall * 1.1, 1.8)
		smoke.one_shot = false
		smoke.explosiveness = 0.0
		add_child(smoke)
	if _lights < MOST_LIGHTS:
		_lights += 1
		_light = OmniLight3D.new()
		_light.light_color = LIGHT
		_light.omni_range = clampf(tall * 14.0, 3.5, 7.0)
		_light.position.y = tall
		add_child(_light)


func _exit_tree() -> void:
	all.erase(self)
	if _light and is_queued_for_deletion():
		_lights -= 1
		_light = null


## How far off it is felt, in metres.
func reach() -> float:
	return 0.3 + tall * global_basis.get_scale().y * 3.2


## Leaps up from nothing, a little too high, and settles.
func flare(seconds := 0.45, height := 1.0) -> void:
	scale = Vector3.ONE * 0.05
	create_tween().tween_property(self, "scale", Vector3.ONE * height, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shrinks to nothing and frees itself.
func die_down(seconds := 0.3) -> void:
	var down := create_tween()
	down.tween_property(self, "scale", Vector3.ONE * 0.05, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	down.tween_callback(queue_free)


func _process(delta: float) -> void:
	_time += delta
	if _light:
		_light.light_energy = 1.3 + 0.2 * sin(_time * 9.0) + 0.14 * sin(_time * 23.0)


func _add_tongue(at: Vector3, share: float) -> void:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://matter/flame.gdshader")
	skin.set_shader_parameter("seed", _time + share * 7.0)
	skins.append(skin)
	var fire := MeshInstance3D.new()
	fire.mesh = _sheet
	fire.scale = Vector3.ONE * tall * 1.25 * share
	fire.position = at + Vector3.DOWN * tall * 0.06
	fire.material_override = skin
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(fire)
