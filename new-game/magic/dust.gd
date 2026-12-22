class_name Dust
extends Aura
## Earth and wind together make a fine dust. It settles on the ground and on whatever stands
## there, and every mark shows in it: footprints, and on things the marks of fingers.

## How far round it settles, and how many seconds it lies there once the spell has broken.
const REACH := 1.5
const LIES := 60.0
## From this much Strength on it shows old prints as well.
const SHARP := 2.0
## Seconds for it to come down.
const FALLS := 1.6
## Seconds between two looks at which things it lies on.
const LOOKS := 0.25
const PALE := Color("e9d9b4")
## It covers what is this far above it, and this far below. That leaves out hats.
const HIGH := 1.0
const DEEP := 1.6

static var all: Array[Dust] = []

## An arrow of it goes right through a thing and dusts only that, well enough to tell whose
## fingers those are.
var thing: Thing

var _part := MeshInstance3D.new()
var _paint := ShaderMaterial.new()
var _on: Array[Thing] = []
var _since := INF


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)
	for one in _on:
		_clean(one)


func _ready() -> void:
	spreads = FALLS
	super()
	Traces.wake(cast.world)
	_paint.shader = load("res://magic/look/dust.gdshader")
	var box := BoxMesh.new()
	box.size = Vector3(2, 1, 2)
	_part.mesh = box
	_part.material_override = _paint
	_part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_part.position.y = (HIGH - DEEP) / 2.0
	add_child(_part)
	if thing:
		_say_whose()
	if carrier == null:
		cast.world.add_child(Shapes.smoke(global_position + Vector3.UP * 0.35, PALE, 16, minf(reach, 2.5) * 0.8, 0.12, FALLS * 1.3, 1.0))


func left_by(touch: Touch) -> Aura:
	super(touch)
	thing = touch.only
	lasts = LIES * touch.power
	return self


func _measure() -> void:
	if thing:
		reach = thing.half_size() + 0.05
	elif carrier is SpellLaser:
		reach = REACH * 0.7 * sqrt(power)
	else:
		reach = maxf(REACH * sqrt([1.0, 4.0, 8.0, 12.0, 16.0][clampi(size, 0, 4)] * power), wide)


func _say_whose() -> void:
	var what := (thing.facts.name as String).to_lower()
	if thing.came_from == Vector3.INF:
		cast.say("Finger marks on the %s" % what, "None of them are yours. Somebody else put it here.")
	else:
		cast.say("Finger marks on the %s" % what, "The newest are your own.")


func _go(delta: float) -> void:
	if thing != null:
		if not is_instance_valid(thing):
			queue_free()
			return
		if thing.is_inside_tree():
			global_position = thing.middle()
	_part.visible = grown > 0.02 and thing == null
	_part.scale = Vector3(reach, HIGH + DEEP, reach)
	_paint.set_shader_parameter("settled", grown)
	_since += delta
	if _since < LOOKS and not _is_leaving:
		return
	_since = 0.0
	var now_on: Array = [thing] if thing else Matter.current.things.filter(func(one: Thing) -> bool: return one.is_inside_tree() and Geometry3D.get_closest_point_to_segment(one.middle(), from, global_position).distance_to(one.middle()) < reach + one.half_size() * 0.3)
	for one: Variant in _on:
		if is_instance_valid(one) and not now_on.has(one):
			_clean(one)
	_on.assign(now_on)
	for one in _on:
		one.skin.set_shader_parameter("dusted", grown)


static func _clean(one: Variant) -> void:
	if is_instance_valid(one):
		(one as Thing).skin.set_shader_parameter("dusted", 0.0)
