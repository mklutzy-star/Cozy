class_name Gust
extends Node3D
## A gust of wind, for about a second. With a way to go it runs on over the ground.
## Without one it goes outwards, all round. Whoever makes it shows it.

const LASTS := 0.9
## In metres a second. A slower wind fans a fire. From here on it blows a small one out,
## and drives a big one along.
const HARD := 10.0
## Wind from magic pushes this many times as hard as weather of its speed would, so that
## 5 m/s takes leaves along, 10 m/s papers and a chair, and 18 m/s a cart.
const PUSHES := 4.0

## Metres a second.
var speed := 5.0
## Where it runs to. Zero for all round.
var way := Vector3.ZERO
## How far it goes, and how far to either side of its line it is felt.
var reach := 3.0
var wide := 0.9

var _age := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var matter := Matter.current
	if way:
		var from := global_position + Vector3.UP * 0.2
		var wall := matter.ray(from, from + way * reach, Matter.GROUND | Matter.BARRIER)
		if wall:
			reach = maxf(global_position.distance_to(wall.position), 0.5)
	matter.blown.emit(global_position + way * reach * 0.5, reach * (0.6 if way else 1.0), (way if way else Vector3.UP) * speed)
	for blaze: Blaze in matter.blazes.duplicate():
		var there := blaze.global_position
		var out := there - global_position
		if way:
			out = there - Geometry3D.get_closest_point_to_segment(there, global_position, global_position + way * reach)
		if not blaze.is_burning() or out.length() > (wide + 0.4 if way else reach):
			continue
		if speed < HARD:
			blaze.fan()
		else:
			blaze.gust(way if way else Vector3(out.x, 0, out.z).normalized())


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	if _age > LASTS:
		queue_free()
		return
	var now := speed * sqrt(1.0 - _age / LASTS)
	if way:
		Matter.current.blow_along(global_position, global_position + way * reach, wide, now, PUSHES)
	else:
		Matter.current.blow_out(global_position, reach, now, PUSHES)
