class_name AimMark
extends MultiMeshInstance3D
## Shows where a thrown line would land, while it is aimed: square dots along its way, and
## a ring of them as wide as what it does there.

const DOT := 0.07
## Dots along the way of each, dots in its ring, and how many of them at most.
const ALONG := 12
const RING := 18
const MOST := 3 * (ALONG + RING)
## The first dot is this far along the way, so that none is in the detective's face.
const BEGINS := 1.2


func _ready() -> void:
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * DOT
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	dot.material = paint
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = dot
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	global_transform = Transform3D.IDENTITY
	visible = false


## `target` is what LineCast.look found. An empty one takes the dots away.
func show_for(target: Dictionary) -> void:
	visible = target.has("lands")
	if not visible:
		return
	var color: Color = target.color
	var count := 0
	for landing: Dictionary in target.lands:
		var points: PackedVector3Array = landing.points
		# Evenly along its way, however many steps that was worked out in.
		var long := 0.0
		for n in range(1, points.size()):
			long += points[n - 1].distance_to(points[n])
		var gone := 0.0
		var next := BEGINS
		for n in range(1, points.size()):
			var step := points[n - 1].distance_to(points[n])
			while next <= gone + step and next < long - 0.3 and count < MOST:
				count = _dot(count, points[n - 1].lerp(points[n], (next - gone) / maxf(step, 0.001)), color.darkened(0.15))
				next += maxf((long - BEGINS) / ALONG, 0.5)
			gone += step
		var hit: Dictionary = landing.hit
		var normal: Vector3 = hit.get("normal", Vector3.UP)
		var lie := Shapes.upright_on(normal)
		var reach: float = target.reach
		for n in RING:
			if count >= MOST:
				break
			var out := Vector2.from_angle(TAU * n / RING) * reach
			var at: Vector3 = hit.position + lie * Vector3(out.x, 0.0, out.y)
			# Each lies on whatever is under it there.
			var under := Matter.current.ray(at + normal * 0.6, at - normal * 0.9, Matter.GROUND | Matter.BIG)
			count = _dot(count, (under.position if under else at) + normal * 0.06, color)
	multimesh.visible_instance_count = count


func _dot(n: int, at: Vector3, color: Color) -> int:
	multimesh.set_instance_transform(n, Transform3D(Basis.IDENTITY, at))
	multimesh.set_instance_color(n, color)
	return n + 1
