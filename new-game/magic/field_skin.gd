class_name FieldSkin
extends MeshInstance3D
## What a force field looks like: one closed skin with lines of force that run from pole to
## pole. Round a ball it is a ball, and round a wall a slab with round edges. It opens from
## its middle outwards, and rings run over it from wherever it is touched.

## What fills it, for what is in it: a colour, and how much of it there is.
const FILLS := {
	"held_water": Color(0.32, 0.64, 0.88, 0.5),
	"pocket": Color(0.10, 0.05, 0.22, 0.55),
	"boiler": Color(0.95, 0.96, 0.97, 0.2),
	"still": Color(0.93, 0.90, 1.0, 0.14),
	"kept_fire": Color(1.0, 0.62, 0.25, 0.09),
	"glasshouse": Color(0.72, 0.95, 0.58, 0.07),
	"air": Color(0.86, 0.97, 1.0, 0.07),
}
## Metres between two lines, and between two bits of one.
const LINES := 0.17
const BITS := 0.15
const SIDES := 24
const RINGS := 14

## The poles of a ball lean over a little.
static var _leans := Basis.from_euler(Vector3(0.18, 0.0, -0.34))

var paint := ShaderMaterial.new()
## From its middle to its sides, and how round its edges are. For a ball all are its radius.
var half := Vector3.ONE
var bend := 1.0


func _init(for_half := Vector3.ONE, for_bend := 1.0, what: Ball = null) -> void:
	dress(what)
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	half = for_half
	bend = for_bend
	if is_ball():
		mesh = ball_mesh()
		scale = half
	else:
		mesh = _made(half, bend)
		var once := 4.0 * (half.x + half.z - 2.0 * bend) + TAU * bend
		paint.set_shader_parameter("lines", Vector2(maxf(roundf(once / LINES / 4.0) * 4.0, 16.0), maxf(half.y * 2.0 / BITS, 9.0)))
	paint.set_shader_parameter("grown", 0.0)


## The skin of a ball one from its middle to its side.
static func ball_mesh() -> Mesh:
	return SpellLook.shared("shell", func() -> Mesh: return _made(Vector3.ONE, 1.0))


## Shows what is in it.
func dress(what: Ball) -> void:
	paint.shader = load("res://magic/look/unseen.gdshader" if what and what.can("unseen") else "res://magic/look/field.gdshader")
	if what == null:
		return
	paint.set_shader_parameter("stopped", 1.0 if what.can("still") else 0.0)
	for id: String in FILLS:
		if what.can(id):
			paint.set_shader_parameter("fill", FILLS[id])
			break


func is_ball() -> bool:
	return half.is_equal_approx(Vector3.ONE * bend)


func open(seconds := 0.35) -> void:
	create_tween().tween_property(paint, "shader_parameter/grown", 1.0, seconds).from(0.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## It lets go of its lines and is gone.
func close(seconds := 0.35) -> void:
	var fade := create_tween()
	fade.tween_property(paint, "shader_parameter/grown", 0.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	fade.tween_callback(queue_free)


## How far something is from it, in metres. Less than 0 is inside. `at` is seen from its
## middle.
static func away(at: Vector3, its_half: Vector3, its_bend: float) -> float:
	var off := at.abs() - (its_half - Vector3.ONE * its_bend)
	return off.max(Vector3.ZERO).length() + minf(maxf(off.x, maxf(off.y, off.z)), 0.0) - its_bend


## Which way is out from the nearest part of it.
static func out_of(at: Vector3, its_half: Vector3, its_bend: float) -> Vector3:
	const E := 0.002
	var here := away(at, its_half, its_bend)
	var way := Vector3(away(at + Vector3(E, 0, 0), its_half, its_bend) - here, away(at + Vector3(0, E, 0), its_half, its_bend) - here, away(at + Vector3(0, 0, E), its_half, its_bend) - here)
	return way.normalized() if way.length() > 0.0001 else Vector3.UP


## A hollow body in this shape.
static func body(its_half: Vector3, its_bend: float) -> ConcavePolygonShape3D:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	var corners := _corners(its_half, its_bend, 16, 10)
	var faces := PackedVector3Array()
	for n in 10:
		for k in 16:
			var i := n * 17 + k
			for corner: int in [i, i + 1, i + 17, i + 1, i + 18, i + 17]:
				faces.append(corners[corner][0])
	shape.set_faces(faces)
	return shape


static func _made(its_half: Vector3, its_bend: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Array in _corners(its_half, its_bend, SIDES, RINGS):
		tool.set_normal(corner[1])
		tool.set_uv(corner[2])
		tool.add_vertex(corner[0])
	for n in RINGS:
		for k in SIDES:
			var i := n * (SIDES + 1) + k
			for corner: int in [i, i + 1, i + SIDES + 1, i + 1, i + SIDES + 2, i + SIDES + 1]:
				tool.add_index(corner)
	return tool.commit()


## Every corner as [spot, normal, UV]. UV.y runs from pole to pole and UV.x round it, both
## by how far it is along the skin, so that its lines are as close together everywhere.
static func _corners(its_half: Vector3, its_bend: float, sides: int, rings: int) -> Array[Array]:
	var core := its_half - Vector3.ONE * its_bend
	var is_round := core.length() < 0.001
	# Once round it: four straight sides and four round corners.
	var arc := its_bend * PI / 2.0
	var once := 4.0 * (core.x + core.z) + 4.0 * arc
	# From the bottom to the top: in to the edge, round it, up the side, round it, and back.
	var flat := maxf(core.x, core.z)
	var up := 2.0 * flat + 2.0 * arc + 2.0 * core.y
	var all: Array[Array] = []
	for n in rings + 1:
		var climb := up * n / rings
		var lean := 0.0
		var high := 0.0
		var share := 1.0
		if climb < flat:
			lean = -PI / 2.0
			high = -core.y
			share = climb / flat
		elif climb < flat + arc:
			lean = (climb - flat) / its_bend - PI / 2.0
			high = -core.y
		elif climb < flat + arc + 2.0 * core.y:
			high = climb - flat - arc - core.y
		elif climb < up - flat or flat == 0.0:
			lean = (climb - flat - arc - 2.0 * core.y) / its_bend
			high = core.y
		else:
			lean = PI / 2.0
			high = core.y
			share = (up - climb) / flat
		for k in sides + 1:
			var along := once * k / sides
			var corner := Vector2(core.x, -core.z)
			var out := Vector2.RIGHT
			var signs: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
			var lengths: Array[float] = [2.0 * core.z, 2.0 * core.x, 2.0 * core.z, 2.0 * core.x]
			for side in 4:
				var from := corner
				corner = Vector2(core.x * signs[side].x, core.z * signs[side].y)
				out = Vector2.RIGHT.rotated(side * PI / 2.0)
				if along <= lengths[side] and lengths[side] > 0.0:
					corner = from.lerp(corner, along / lengths[side])
					break
				along -= lengths[side]
				if along <= arc or side == 3:
					out = out.rotated(along / its_bend)
					break
				along -= arc
			var normal := Vector3(out.x * cos(lean), sin(lean), out.y * cos(lean))
			var spot := Vector3(corner.x * share, high, corner.y * share) + normal * its_bend
			if is_round:
				spot = _leans * spot
				normal = _leans * normal
			all.append([spot, normal, Vector2(float(k) / sides, float(n) / rings)])
	return all
