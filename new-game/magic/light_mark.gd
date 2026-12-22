class_name LightMark
extends Node3D
## What an arrow of light leaves on what it went into: the sign of light, that glows wherever
## the thing goes, and can be seen through walls.

## Seconds, for each time as strong.
const LASTS := 300.0
const FADES := 1.5
## How big the sign is, how thick its lines and the dark rim round them are, and how far it
## floats above a thing.
const SIZE := 0.17
const THICK := 0.045
const RIM := 0.095
const INK := Color("1b1826")
const ABOVE := 0.3
const BOBS := 0.02
## Drawn after everything but the dark.
const LATE := 60

static var all: Array[LightMark] = []

## The thing that it is on, or null for a wall.
var on: Thing
var left := LASTS

var _age := 0.0
var _paints: Array[ShaderMaterial] = []
var _glow := Glow.new(PageMarks.color("light"), 0.7, 2.4)


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


## Marks what an arrow has gone into at `at`. One that is marked already glows on for longer.
static func put_on(thing: Thing, at: Vector3, power: float, world: Node3D) -> void:
	for one in all:
		if one.on == thing and (thing or one.global_position.distance_to(at) < 1.0):
			one.left = LASTS * power
			return
	var mark := LightMark.new()
	mark.on = thing
	mark.left = LASTS * power
	if thing:
		# It goes into the bag with it, and comes out with it.
		thing.add_child(mark)
	else:
		mark.position = at
		world.add_child(mark)


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# The rim keeps it clear of whatever is bright behind it.
	_draw_sign(RIM, INK, INK, LATE)
	_draw_sign(THICK, PageMarks.color("light"), PageMarks.color("light", "pale"), LATE + 1)
	add_child(_glow)


func _draw_sign(thick: float, color: Color, pale: Color, late: int) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://magic/look/light_mark.gdshader")
	paint.set_shader_parameter("color", color)
	paint.set_shader_parameter("pale", pale)
	paint.render_priority = late
	_paints.append(paint)
	var part := MeshInstance3D.new()
	part.mesh = Shapes.glyph(PageMarks.strokes("light"), SIZE, thick)
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# It is drawn bigger from far off.
	part.extra_cull_margin = 4.0
	add_child(part)


func _process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	left -= delta
	if left <= 0.0:
		queue_free()
		return
	if is_instance_valid(on):
		global_position = on.look.global_position + Vector3.UP * (on.half_size() + ABOVE + BOBS * sin(_age * 1.9))
	var shown := minf(minf(_age, left) / FADES, 1.0)
	for paint in _paints:
		paint.set_shader_parameter("shown", shown)
	_glow.energy = 0.7 * shown
