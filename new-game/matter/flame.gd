class_name Flame
extends Node3D
## A flame of any size, with embers and smoke if it is big, and a warm light.

const LIGHT := Color("ffb066")
## From the hottest part to the rim. Black fire gives no light and no smoke.
const KINDS := {
	"black": [Color(0.13, 0.07, 0.26), Color(0.28, 0.14, 0.54), Color(0.46, 0.24, 0.80), Color(1.0, 0.52, 0.22)],
	"flare": [Color(1.0, 1.0, 1.0), Color(1.0, 0.97, 0.80), Color(1.0, 0.87, 0.48), Color(1.0, 0.68, 0.26)],
}
## Flames taller than this have more than one tongue, and throw embers.
const BIG := 0.2
## A flame this tall is the pixel fire as it is drawn. A taller one is that many times as big.
const AS_DRAWN := 0.36

## Every flame that gives off heat.
static var all: Array[Flame] = []

static var _sheet: QuadMesh

## Height in metres.
var tall := 0.06
## "black" or "flare", or the usual one.
var kind := ""
var shines := true
## Some are only for show, and don't warm what is round them.
var warms := true
var skins: Array[ShaderMaterial] = []

## A fire is drawn in squares, as the spells are. A candle flame is too small for that.
## The squares are drawn where the flame is, and outlive it by a moment.
var _pixels: Flecks
var _in_pixels := false
## How many times its height it has grown to.
var _height := 1.0



func _enter_tree() -> void:
	if warms:
		all.append(self)


func _ready() -> void:
	if _sheet == null:
		_sheet = QuadMesh.new()
		_sheet.size = Vector2(0.72, 1.0)
		_sheet.center_offset = Vector3(0, 0.5, 0)
	_in_pixels = tall > BIG and kind == ""
	set_process(_in_pixels)
	if not _in_pixels:
		_add_tongue(Vector3.ZERO, 1.0)
	if not shines:
		return
	if kind == "black":
		if tall > BIG:
			_add_tongue(Vector3(-0.22, 0, 0.06) * tall, 0.62)
			_add_tongue(Vector3(0.24, 0, -0.05) * tall, 0.52)
		return
	if tall > BIG and not _in_pixels:
		_add_tongue(Vector3(-0.22, 0, 0.06) * tall, 0.62)
		_add_tongue(Vector3(0.24, 0, -0.05) * tall, 0.52)
		add_child(Shapes.embers(tall))
		var smoke := Shapes.smoke(Vector3(0, tall * 1.05, 0), Color("5a5552"), 5, tall * 0.42, tall * 1.1, 1.8)
		smoke.one_shot = false
		smoke.explosiveness = 0.0
		add_child(smoke)
	var glow: Glow
	if kind == "flare":
		glow = Glow.new(Color("fff0c8"), 2.6, clampf(tall * 20.0, 5.0, 10.0))
	else:
		glow = Glow.new(LIGHT, 1.3, clampf(tall * 14.0, 3.5, 7.0))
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


## Grows or shrinks to so many times its height.
func grow_to(height: float, seconds := 0.35) -> void:
	var before := _big()
	_height = height
	create_tween().tween_property(self, "scale", Vector3.ONE * height, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _in_pixels and _big() != before:
		_end_pixels()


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


func _add_tongue(at: Vector3, share: float) -> void:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://matter/flame.gdshader")
	skin.set_shader_parameter("seed", randf() * 10.0 + share * 7.0)
	if KINDS.has(kind):
		for n in 4:
			var tone: Color = KINDS[kind][n]
			skin.set_shader_parameter(["core", "inner", "outer", "rim"][n], Vector3(tone.r, tone.g, tone.b))
	skins.append(skin)
	var fire := MeshInstance3D.new()
	fire.mesh = _sheet
	fire.scale = Vector3.ONE * tall * 1.25 * share
	fire.position = at + Vector3.DOWN * tall * 0.06
	fire.material_override = skin
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(fire)
