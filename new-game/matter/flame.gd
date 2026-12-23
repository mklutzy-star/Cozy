class_name Flame
extends Node3D
## A flame of any size, with embers and smoke if it is big, and a warm light.

const LIGHT := Color("ffb066")
## Flames taller than this are drawn in squares.
const BIG := 0.2
## A flame this tall is the pixel fire as it is drawn. A taller one is that many times as big.
const AS_DRAWN := 0.36

## Every flame that gives off heat.
static var all: Array[Flame] = []

static var _sheet: QuadMesh

## Height in metres.
var tall := 0.06
var shines := true

## A fire is drawn in squares. A candle flame is too small for that. The squares are drawn
## where the flame is, and outlive it by a moment.
var _pixels: Flecks
var _in_pixels := false
## How many times its height it has grown to.
var _height := 1.0


func _enter_tree() -> void:
	all.append(self)


func _ready() -> void:
	if _sheet == null:
		_sheet = QuadMesh.new()
		_sheet.size = Vector2(0.72, 1.0)
		_sheet.center_offset = Vector3(0, 0.5, 0)
	_in_pixels = tall > BIG
	set_process(_in_pixels)
	if not _in_pixels:
		_add_tongue()
	if not shines:
		return
	var glow := Glow.new(LIGHT, 1.3, clampf(tall * 14.0, 3.5, 7.0))
	glow.flickers = true
	glow.position.y = tall
	add_child(glow)


func _exit_tree() -> void:
	all.erase(self)
	_end_pixels()


func _process(_delta: float) -> void:
	if not is_instance_valid(_pixels):
		_pixels = Flecks.lasting("fire", global_position, _big())
		(Matter.current if Matter.current else get_parent()).add_child(_pixels)
	_pixels.global_position = global_position


## How big a fire of squares this is: 1 is about a metre tall, with its smoke.
func _big() -> float:
	return snappedf(clampf(tall * _height / AS_DRAWN, 0.5, 2.5), 0.25)


func _end_pixels() -> void:
	if is_instance_valid(_pixels):
		_pixels.finish()
	_pixels = null


## How far off it is felt, in metres.
func reach() -> float:
	return 0.3 + tall * global_basis.get_scale().y * 3.2


## Leaps up from nothing, a little too high, and settles.
func flare(seconds := 0.45, height := 1.0) -> void:
	_height = height
	scale = Vector3.ONE * 0.05
	create_tween().tween_property(self, "scale", Vector3.ONE * height, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shrinks to nothing and frees itself.
func die_down(seconds := 0.3) -> void:
	set_process(false)
	_end_pixels()
	var down := create_tween()
	down.tween_property(self, "scale", Vector3.ONE * 0.05, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	down.tween_callback(queue_free)


func _add_tongue() -> void:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://matter/flame.gdshader")
	skin.set_shader_parameter("seed", randf() * 17.0)
	var fire := MeshInstance3D.new()
	fire.mesh = _sheet
	fire.scale = Vector3.ONE * tall * 1.25
	fire.position = Vector3.DOWN * tall * 0.06
	fire.material_override = skin
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(fire)
