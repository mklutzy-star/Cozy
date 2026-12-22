class_name Rainbow
extends Aura
## Light in wind and rain throws a rainbow. It rises where the spell broke, and comes down
## where the nearest sign in hidden ink is that nobody has found yet. With none left it only
## stands across the way, to be looked at.

## Seconds that it is there once the spell has broken, and that it takes to reach across.
const LASTS := 12.0
const RISES := 1.6
## How far off a sign may be, in metres. Without one it comes down this far to the side.
const FAR := 220.0
const NEAR := 11.0
## How high it rises and how wide it is, as a share of how far across, and at most.
const HIGH := 0.36
const HIGHEST := 34.0
const WIDE := 0.055
const WIDEST := 3.4
const PARTS := 48

## Where it comes down, and whether something is hidden there.
var goal := Vector3.INF
var leads_somewhere := false

var _part := MeshInstance3D.new()
var _paint := ShaderMaterial.new()
var _is_down := false


func left_by(touch: Touch) -> Aura:
	super(touch)
	lasts = LASTS * sqrt(touch.power)
	return self


func _ready() -> void:
	spreads = RISES
	super()
	_part.mesh = SpellLook.shared("rainbow", _mesh)
	_part.top_level = true
	_part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_part.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	_paint.shader = load("res://magic/look/rainbow.gdshader")
	_part.material_override = _paint
	add_child(_part)
	_part.global_transform = Transform3D.IDENTITY
	_find_an_end()


## A strip from 0 to 1 that the shader bends into an arc.
static func _mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for n in PARTS + 1:
		for side in 2:
			tool.set_uv(Vector2(float(n) / PARTS, side))
			tool.add_vertex(Vector3(float(n) / PARTS, side, 0))
	return tool.commit()


func _find_an_end() -> void:
	var nearest := FAR
	for mark in HiddenMark.all:
		var away := mark.global_position.distance_to(global_position)
		if away < nearest and not HiddenMark.found.has(mark.element):
			nearest = away
			goal = mark.global_position + mark.global_basis.z * 0.4
			leads_somewhere = true
	if goal == Vector3.INF:
		var side := (global_position - cast.player.global_position).cross(Vector3.UP)
		side.y = 0.0
		goal = global_position + (side.normalized() if side.length() > 0.1 else Vector3.RIGHT) * NEAR
	# Down to the ground at its far end.
	var ground := Matter.current.ray(goal + Vector3.UP * 0.2, goal + Vector3.DOWN * 12.0, Matter.GROUND)
	if ground:
		goal = ground.position
	var across := global_position.distance_to(goal)
	_paint.set_shader_parameter("high", clampf(across * HIGH, 2.2, HIGHEST))
	_paint.set_shader_parameter("wide", clampf(across * WIDE, 0.45, WIDEST))
	if leads_somewhere:
		cast.say("A rainbow", "They say that something is hidden where it ends.")


func _go(_delta: float) -> void:
	_paint.set_shader_parameter("begins", global_position + Vector3.DOWN * 0.4)
	_paint.set_shader_parameter("ends", goal)
	_paint.set_shader_parameter("grown", 1.0 if _is_leaving else grown)
	_paint.set_shader_parameter("clear", grown if _is_leaving else 1.0)
	if grown >= 1.0 and not _is_down:
		_is_down = true
		cast.world.add_child(Shapes.sparks(goal + Vector3.UP * 0.2, Color("fff4c8"), 30, 2.8, 1.1, 0.07, 2.0))
