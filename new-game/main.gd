extends Node2D
## Placeholder scene: draws a circle under every finger, to prove touch works.

var touches: Dictionary[int, Vector2] = {}


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index] = event.position
		else:
			touches.erase(event.index)
		queue_redraw()
	elif event is InputEventScreenDrag:
		touches[event.index] = event.position
		queue_redraw()


func _draw() -> void:
	for point: Vector2 in touches.values():
		draw_circle(point, 60.0, Color("f2b872"))
