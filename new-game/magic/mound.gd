class_name Mound
extends AnimatableBody3D
## Ground that has been asked to rise: a low hump with sides gentle enough to
## walk up. It sinks back after a while.

const WIDE := 1.25
const STAYS := 60.0
const MOST := 14

static var _all: Array[Mound] = []

## Matches the ground or floor it comes out of.
var skin: Material
var tall := 0.45
## A pillar has steep sides and a flat top to stand on.
var pillar := false
var spell: LastingSpell
## Whoever may be standing where it comes up.
var rider: Player
## How high up its top ends.
var top := 0.0

var _rising := true


func _ready() -> void:
	collision_layer = Matter.GROUND
	collision_mask = 0
	sync_to_physics = false
	var points := PackedVector3Array()
	var rings: Array = [[-0.25, WIDE], [tall * 0.6, 0.82], [tall, 0.5]]
	if pillar:
		rings = [[-0.3, 0.95], [tall * 0.5, 0.82], [tall, 0.78]]
	const SIDES := 9
	for ring: Array in rings:
		for n in SIDES:
			var out := float(ring[1]) * (1.0 + 0.07 * sin(n * 2.4))
			points.append(Vector3(cos(TAU * n / SIDES) * out, ring[0], sin(TAU * n / SIDES) * out))
	points.append(Vector3(0, tall + (0.0 if pillar else 0.02), 0))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for n in SIDES:
		var next := (n + 1) % SIDES
		for k in 2:
			for corner: int in [k * SIDES + n, k * SIDES + next, (k + 1) * SIDES + n, k * SIDES + next, (k + 1) * SIDES + next, (k + 1) * SIDES + n]:
				tool.set_uv(_patch(points[corner]))
				tool.add_vertex(points[corner])
		for corner: int in [2 * SIDES + n, 2 * SIDES + next, 3 * SIDES]:
			tool.set_uv(_patch(points[corner]))
			tool.add_vertex(points[corner])
	tool.generate_normals()
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.material_override = skin
	add_child(part)
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var shape := CollisionShape3D.new()
	shape.shape = hull
	add_child(shape)
	_all.append(self)
	if _all.size() > MOST:
		_all[0].sink()
	var foot := position.y
	top = foot + tall
	position.y = foot - tall - 0.1
	if rider:
		add_collision_exception_with(rider)
	_move(foot, 0.7).tween_callback(func() -> void:
		_rising = false
		if rider:
			remove_collision_exception_with(rider))
	spell.join(self)
	spell.ended.connect(sink)


## Lifts whoever stands on it. The physics alone would push them aside.
func _physics_process(_delta: float) -> void:
	if not _rising or not rider:
		return
	var off := rider.global_position - global_position
	if Vector2(off.x, off.z).length() < (0.85 if pillar else 0.6) and off.y < tall + 0.05 and off.y > -0.5:
		rider.global_position.y = global_position.y + tall + 0.01
		rider.velocity.y = 0.0


## Which bit of ground is painted here, as if the sides were folded out flat.
func _patch(point: Vector3) -> Vector2:
	var flat := Vector2(point.x, point.z)
	return flat + flat.normalized() * (tall - point.y)


func _exit_tree() -> void:
	_all.erase(self)


func sink() -> void:
	if not _all.has(self):
		return
	_all.erase(self)
	if is_instance_valid(spell):
		spell.part(self)
	_move(position.y - tall - 0.3, 1.5).tween_callback(queue_free)


func _move(to: float, seconds: float) -> Tween:
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "position:y", to, seconds).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void: Matter.current.water.recheck())
	return tween
