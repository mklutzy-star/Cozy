class_name LastingSpell
extends Node
## A spell that goes on for as long as its paper does. Pull the paper away, wet
## it or burn it, and the spell ends.

signal ended

var sheet: Thing
var skin: ShaderMaterial
var lasts := 20.0
## Seconds at the end over which the drawing fades, leaving holes.
var fades_over := 3.0
## Says whether the thing it was cast on is still there.
var still_there := func() -> bool: return true

var _time := 0.0


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_time += delta
	var on := is_instance_valid(sheet) and sheet.spell_on
	if on and _time < lasts and still_there.call():
		skin.set_shader_parameter("spent", clampf((_time - lasts + fades_over) / fades_over, 0.0, 1.0))
		return
	skin.set_shader_parameter("spent", 1.1)
	if is_instance_valid(sheet):
		sheet.end_spell()
		sheet.collision_layer = Matter.SMALL
	ended.emit()
	queue_free()
