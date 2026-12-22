@tool
class_name BlockKit
extends RefCounted
## Collects flat-sided blocks into one vertex-coloured mesh.

var _tool := SurfaceTool.new()


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func box(centre: Vector3, turn: Basis, size: Vector3, color: Color) -> void:
	var h := size / 2.0
	for side in 4:
		var spin := turn * Basis(Vector3.UP, side * PI / 2.0)
		var wide := h.x if side % 2 == 0 else h.z
		var deep := h.z if side % 2 == 0 else h.x
		_quad(centre, spin, [Vector3(-wide, -h.y, deep), Vector3(wide, -h.y, deep), Vector3(wide, h.y, deep), Vector3(-wide, h.y, deep)], color)
	_quad(centre, turn, [Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)], color)
	_quad(centre, turn, [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)], color.darkened(0.3))


## A pitched roof whose ridge runs along X. `base` is the middle of its underside.
func gable(base: Vector3, turn: Basis, size: Vector3, color: Color, ends: Color) -> void:
	var x := size.x / 2.0
	var z := size.z / 2.0
	_quad(base, turn, [Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(x, size.y, 0), Vector3(-x, size.y, 0)], color)
	_quad(base, turn, [Vector3(x, 0, -z), Vector3(-x, 0, -z), Vector3(-x, size.y, 0), Vector3(x, size.y, 0)], color)
	_quad(base, turn, [Vector3(-x, 0, -z), Vector3(x, 0, -z), Vector3(x, 0, z), Vector3(-x, 0, z)], color.darkened(0.4))
	_triangle(base, turn, [Vector3(x, 0, z), Vector3(x, 0, -z), Vector3(x, size.y, 0)], ends)
	_triangle(base, turn, [Vector3(-x, 0, -z), Vector3(-x, 0, z), Vector3(-x, size.y, 0)], ends)


func pyramid(base: Vector3, turn: Basis, size: Vector3, color: Color) -> void:
	var x := size.x / 2.0
	var z := size.z / 2.0
	var corners: Array[Vector3] = [Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(x, 0, -z), Vector3(-x, 0, -z)]
	for n in 4:
		_triangle(base, turn, [corners[n], corners[(n + 1) % 4], Vector3(0, size.y, 0)], color)
	_quad(base, turn, [corners[3], corners[2], corners[1], corners[0]], color.darkened(0.4))


func drum(base: Vector3, radius: float, tall: float, color: Color) -> void:
	const SIDES := 10
	for n in SIDES:
		var a := Vector3(cos(TAU * n / SIDES), 0, -sin(TAU * n / SIDES)) * radius
		var b := Vector3(cos(TAU * (n + 1) / SIDES), 0, -sin(TAU * (n + 1) / SIDES)) * radius
		var up := Vector3.UP * tall
		_quad(base, Basis.IDENTITY, [a, b, b + up, a + up], color)
		_triangle(base, Basis.IDENTITY, [a + up, b + up, up], color)


## A flat panel facing +Z, for doors and windows.
func panel(centre: Vector3, turn: Basis, size: Vector2, color: Color) -> void:
	var h := size / 2.0
	_quad(centre, turn, [Vector3(-h.x, -h.y, 0), Vector3(h.x, -h.y, 0), Vector3(h.x, h.y, 0), Vector3(-h.x, h.y, 0)], color)


func commit(material: Material) -> ArrayMesh:
	_tool.index()
	var mesh := _tool.commit()
	mesh.surface_set_material(0, material)
	return mesh


# Corners run anticlockwise seen from outside.
func _quad(at: Vector3, turn: Basis, corners: Array[Vector3], color: Color) -> void:
	_triangle(at, turn, [corners[0], corners[1], corners[2]], color)
	_triangle(at, turn, [corners[0], corners[2], corners[3]], color)


func _triangle(at: Vector3, turn: Basis, corners: Array[Vector3], color: Color) -> void:
	var facing := turn * (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
	for n: int in [0, 2, 1]:
		_tool.set_normal(facing)
		_tool.set_color(color.darkened(0.2))
		_tool.add_vertex(at + turn * corners[n])
