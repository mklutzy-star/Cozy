class_name Charge
extends Node
## Lightning that stays in a piece of iron for a while. It glints, and whatever touches the
## iron next will know.

const GLINTS_EVERY := 0.5

## Seconds that it is still in there.
var left := 5.0

var _next := 0.0


static func is_in(thing: Thing) -> bool:
	var charge := thing.get_node_or_null("Charge") as Charge
	return charge != null and charge.left > 0.0


## Lightning goes into a thing for so long, or for as long as what is in it already.
static func put_in(thing: Thing, seconds: float) -> void:
	var charge := thing.get_node_or_null("Charge") as Charge
	if charge:
		charge.left = maxf(charge.left, seconds)
		return
	charge = Charge.new()
	charge.name = "Charge"
	charge.left = seconds
	thing.add_child(charge)


func _process(delta: float) -> void:
	if Matter.current.paused:
		return
	left -= delta
	_next -= delta
	if left <= 0.0:
		queue_free()
	elif _next <= 0.0:
		_next = GLINTS_EVERY
		Matter.current.add_child(Flecks.burst("glints", (get_parent() as Thing).middle(), 0.5))
