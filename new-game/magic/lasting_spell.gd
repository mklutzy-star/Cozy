class_name LastingSpell
extends Node
## A spell that goes on for a while. Some last as long as their paper does: pull
## the paper away, wet it or burn it, and the spell ends. Each one shows as a
## dial at the top of the screen, and tapping the dial ends it.

signal ended

static var all: Array[LastingSpell] = []

## Element and sign, such as "fire" and "rest".
var spell := ""
var sign_name := ""
## The paper that keeps it going, if it has one.
var sheet: Thing
var skin: ShaderMaterial
var lasts := 20.0
## Seconds at the end over which the drawing fades, leaving holes.
var fades_over := 3.0
## Says whether the thing it was cast on is still there.
var still_there := func() -> bool: return true

var _time := 0.0
var _stopped := false


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_time += delta
	var kept := sheet == null and skin == null or is_instance_valid(sheet) and sheet.spell_on
	if kept and not _stopped and _time < lasts and still_there.call():
		if skin:
			skin.set_shader_parameter("spent", clampf((_time - lasts + fades_over) / fades_over, 0.0, 1.0))
		return
	if skin:
		skin.set_shader_parameter("spent", 1.1)
	if is_instance_valid(sheet):
		sheet.end_spell()
		sheet.collision_layer = Matter.SMALL
	ended.emit()
	queue_free()


## Seconds left.
func left() -> float:
	return maxf(lasts - _time, 0.0)


## Gives some of its time back.
func renew(seconds: float) -> void:
	_time = maxf(_time - seconds, 0.0)


func stop() -> void:
	_stopped = true
