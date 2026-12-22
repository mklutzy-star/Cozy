class_name PageAim
extends Node3D
## Pale outlines of where the balls of a page will go, while Cast is held, with a dotted
## line for the way there.

const MOST := 80
const DOTS := 240
## Seconds of flight between two dots.
const STEP := 0.045

var _balls := MultiMeshInstance3D.new()
var _dots := MultiMeshInstance3D.new()
var _skin := ShaderMaterial.new()
var _dot_skin := Shapes.flat(Color.WHITE, 0.75)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_skin.shader = load("res://magic/page_aim.gdshader")
	for part: Array in [[_balls, MOST, 16, 8, 1.0, _skin], [_dots, DOTS, 6, 3, 0.022, _dot_skin]]:
		var ball := SphereMesh.new()
		ball.radial_segments = part[2]
		ball.rings = part[3]
		ball.radius = part[4]
		ball.height = part[4] * 2.0
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = ball
		many.instance_count = part[1]
		many.visible_instance_count = 0
		var shown: MultiMeshInstance3D = part[0]
		shown.multimesh = many
		shown.material_override = part[5]
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# They are wherever the balls are, so the box has to hold everything in reach.
		shown.custom_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
		add_child(shown)


func show_for(groups: Array[PageCast.Group], falls: float, color: Color) -> void:
	global_position = groups[0].middle()
	_skin.set_shader_parameter("color", color)
	_dot_skin.albedo_color = Color(color.lerp(Color.WHITE, 0.5), 0.8)
	var balls: Array[Vector3] = []
	var sizes: Array[float] = []
	var dots: Array[Vector3] = []
	for group in groups:
		if group.after > 0.0:
			continue
		var off := Vector3.ZERO
		if group.how == "circle":
			_add_circles(group, dots)
			if group.zaps > 0.0 or group.speed > 0.0:
				dots.append_array(_way(group, group.middle(), falls))
		elif group.how == "go" or group.how == "drop":
			var way := _way(group, group.middle(), falls)
			off = way[-1] - way[0]
			dots.append_array(way)
		for beam in group.beams:
			_add_line(group.middle(), beam, dots)
		for spot in group.spots:
			balls.append(spot + off)
			sizes.append(group.radius)
	_balls.multimesh.visible_instance_count = mini(balls.size(), MOST)
	for n in mini(balls.size(), MOST):
		_balls.multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * sizes[n]), balls[n] - global_position))
	_dots.multimesh.visible_instance_count = mini(dots.size(), DOTS)
	for n in mini(dots.size(), DOTS):
		_dots.multimesh.set_instance_transform(n, Transform3D(Basis.IDENTITY, dots[n] - global_position))


func clear() -> void:
	_balls.multimesh.visible_instance_count = 0
	_dots.multimesh.visible_instance_count = 0


## The circles that a group goes round on.
static func _add_circles(group: PageCast.Group, dots: Array[Vector3]) -> void:
	var middle := (group.circles.global_position if group.circles else group.centre) + Vector3.UP * PageCast.WAIST
	var done: Array[float] = []
	for spot in group.spots:
		var out := Vector2(spot.x - middle.x, spot.z - middle.z).length()
		if done.any(func(other: float) -> bool: return absf(other - out) < 0.1):
			continue
		done.append(out)
		for n in 28:
			dots.append(middle + Vector3(cos(TAU * n / 28.0), 0, sin(TAU * n / 28.0)) * out)


static func _add_line(from: Vector3, way: Vector3, dots: Array[Vector3]) -> void:
	var hit := Matter.current.ray(from + Vector3.UP * 0.3, from + Vector3.UP * 0.3 + way * SpellLaser.LONG, PageCast.SOLID)
	var far := from.distance_to(hit.position) if hit else SpellLaser.LONG
	for n in floori(far / 0.4):
		dots.append(from + way * n * 0.4)


## Where the middle of a group goes until it meets something.
static func _way(group: PageCast.Group, from: Vector3, falls: float) -> Array[Vector3]:
	var way: Array[Vector3] = [from]
	var at := from
	if group.zaps > 0.0:
		var jump := (group.goal - at).limit_length(group.zaps)
		var stop := Matter.current.ray(at, at + jump, PageCast.SOLID)
		for n in 12:
			way.append(at + (stop.position - at if stop else jump) * n / 12.0)
		at = way[-1]
		if stop or group.speed <= 0.0:
			return way
	var speed := Vector3.ZERO
	if group.speed > 0.0:
		speed = PageCast.aimed(at, group.beyond if group.zaps > 0.0 else group.goal, group.speed, 0.0 if group.is_arrow else falls)
	var flown := 0.0
	var step := STEP * (0.5 if group.is_arrow else 1.0)
	for n in 90:
		if not group.is_arrow:
			speed.y -= PageCast.WEIGHT * falls * step
		var next := at + speed * step
		var hit := Matter.current.ray(at, next + speed.normalized() * group.radius, PageCast.SOLID)
		if hit:
			way.append(hit.position - speed.normalized() * group.radius)
			break
		flown += at.distance_to(next)
		at = next
		way.append(at)
		if flown >= minf(group.stops_at, SpellBall.RANGE):
			break
	return way
