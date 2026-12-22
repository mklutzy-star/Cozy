class_name WindKnots
extends Node3D
## The cord that hangs from a sheet with Knot in its ring, as sailors once bought
## the wind: a knot for every cast. One comes undone each time.

const APART := 0.046
const HEMP := Color("d8c295")

var _knots: Array[MeshInstance3D] = []
var _color: Color
var _time := 0.0
var _swing := 0.12


func _init(count: int, color: Color) -> void:
	_color = color
	# From the middle of the sheet's lower edge.
	position = Vector3(0, -0.122, 0.002)
	var hemp := Shapes.flat(HEMP, 1.0, true)
	var long := APART * (count + 0.8)
	var points := []
	var widths := []
	for n in 8:
		points.append(Vector3(0.004 * sin(n * 2.1), -long * n / 7.0, 0))
		widths.append(0.0028)
	_part(_mesh_of(func(kit: MeshKit) -> void: kit.tube(points, widths, 5, Color.WHITE)), hemp, Vector3.ZERO)
	# A tuft in the element's colour at the end.
	_part(_mesh_of(func(kit: MeshKit) -> void:
		kit.loft([[Vector3.ZERO, 0.003, 0.003], [Vector3(0, -0.012, 0), 0.009, 0.009], [Vector3(0, -0.034, 0), 0.012, 0.012]], 6, Color.WHITE)), Shapes.flat(color, 1.0, true), Vector3(0, -long, 0))
	var knot := _mesh_of(func(kit: MeshKit) -> void:
		# A band wound round the cord, and a loop that sticks out.
		kit.loft([[Vector3(0, -0.011, 0), 0.004, 0.004], [Vector3(0, -0.006, 0), 0.011, 0.01], [Vector3(0, 0.004, 0), 0.012, 0.011], [Vector3(0, 0.011, 0), 0.004, 0.004]], 7, Color.WHITE)
		var loop := []
		var thick := []
		for n in 8:
			var turn := -0.6 + 4.4 * n / 7.0
			loop.append(Vector3(0.017 + 0.01 * cos(turn), 0.01 * sin(turn), 0.004))
			thick.append(0.0026)
		kit.tube(loop, thick, 4, Color.WHITE))
	for n in count:
		var part := _part(knot, hemp, Vector3(0, -APART * (n + 0.7), 0))
		part.rotation.y = 2.1 * n
		_knots.append(part)


func _mesh_of(build: Callable) -> ArrayMesh:
	var kit := MeshKit.new()
	build.call(kit)
	return kit.commit(null, null)


func _part(mesh: ArrayMesh, skin: Material, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = skin
	part.position = at
	add_child(part)
	return part


## The lowest knot slips open, and lets go of what was in it.
func undo() -> void:
	if _knots.is_empty():
		return
	var knot: MeshInstance3D = _knots.pop_back()
	_swing = 0.7
	add_child(Shapes.sparks(knot.position, _color, 14, 1.3, 0.55, 0.014, -0.4))
	var slip := create_tween().set_parallel()
	slip.tween_property(knot, "scale", Vector3(2.2, 0.35, 2.2), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	slip.tween_property(knot, "rotation:y", knot.rotation.y + TAU, 0.32)
	slip.tween_property(knot, "scale", Vector3.ONE * 0.01, 0.16).set_delay(0.16)
	slip.chain().tween_callback(knot.queue_free)


func _process(delta: float) -> void:
	_time += delta
	_swing = move_toward(_swing, 0.12, delta * 0.5)
	rotation.z = _swing * sin(_time * 4.1)
	rotation.x = _swing * 0.6 * sin(_time * 3.3 + 1.0)
