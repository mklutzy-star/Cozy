@tool
class_name TownPlan
extends RefCounted
## Reads the town's placement plan, and keeps a fine grid of what is paved and
## what is built on. The plan's own "about" field explains its numbers.

const SCALE := 2 # grid points per metre
const COLUMNS := 2048
const ROWS := 1024
const ORIGIN := Vector2(-256, -256)

var data: Dictionary
var wall := PackedVector2Array()
## 0 is open ground and 255 is paved.
var paving := PackedByteArray()
## 1 where a building stands.
var built := PackedByteArray()


func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://town/town-plan.json"))
	for point: Array in data.wall:
		wall.append(Vector2(point[0], point[1]))
	paving.resize(COLUMNS * ROWS)
	built.resize(COLUMNS * ROWS)
	for street: Dictionary in data.streets:
		for n in street.points.size() - 1:
			_pave_line(_flat(street.points[n]), _flat(street.points[n + 1]), street.width / 2.0)
	for area: String in ["market_square", "fish_market", "castle_ward"]:
		_pave_area(data.open_areas[area])
	for building: Dictionary in data.buildings:
		_mark_built(building)
	# The passages inside the castle's walls have a floor, so no grass grows there.
	for part: Dictionary in data.castle_walls:
		_mark_built(part)


static func heights() -> PackedFloat32Array:
	return FileAccess.get_file_as_bytes("res://town/town-heights.bin").to_float32_array()


func inside_wall(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, wall)


func is_built(p: Vector2) -> bool:
	return built[_index(p)] > 0


func is_paved(p: Vector2) -> bool:
	return paving[_index(p)] > 60


## The plan turns clockwise seen from above; Godot turns the other way.
static func turn(item: Dictionary) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(-item.map_rotation_deg))


func _index(p: Vector2) -> int:
	var cell := Vector2i((p - ORIGIN) * SCALE)
	return clampi(cell.y, 0, ROWS - 1) * COLUMNS + clampi(cell.x, 0, COLUMNS - 1)


func _pave_line(from: Vector2, to: Vector2, half: float) -> void:
	var low := (from.min(to) - ORIGIN - Vector2.ONE * (half + 1.0)) * SCALE
	var high := (from.max(to) - ORIGIN + Vector2.ONE * (half + 1.0)) * SCALE
	for y in range(maxi(int(low.y), 0), mini(int(high.y) + 1, ROWS)):
		for x in range(maxi(int(low.x), 0), mini(int(high.x) + 1, COLUMNS)):
			var p := (Vector2(x, y) + Vector2.ONE * 0.5) / SCALE + ORIGIN
			var off := p.distance_to(Geometry2D.get_closest_point_to_segment(p, from, to))
			var k := y * COLUMNS + x
			paving[k] = maxi(paving[k], int(255.0 * clampf(half - off + 0.5, 0.0, 1.0)))


func _pave_area(points: Array) -> void:
	var outline := PackedVector2Array()
	var box := Rect2(_flat(points[0]), Vector2.ZERO)
	for point: Array in points:
		outline.append(_flat(point))
		box = box.expand(_flat(point))
	for y in range(int((box.position.y - ORIGIN.y) * SCALE), int((box.end.y - ORIGIN.y) * SCALE) + 1):
		for x in range(int((box.position.x - ORIGIN.x) * SCALE), int((box.end.x - ORIGIN.x) * SCALE) + 1):
			if Geometry2D.is_point_in_polygon((Vector2(x, y) + Vector2.ONE * 0.5) / SCALE + ORIGIN, outline):
				paving[y * COLUMNS + x] = 255


func _mark_built(building: Dictionary) -> void:
	var centre := Vector2(building.x, building.z)
	var angle := deg_to_rad(building.map_rotation_deg)
	var reach := Vector2(building.width, building.depth).length() / 2.0 + 1.0
	for y in range(int((centre.y - reach - ORIGIN.y) * SCALE), int((centre.y + reach - ORIGIN.y) * SCALE) + 1):
		for x in range(int((centre.x - reach - ORIGIN.x) * SCALE), int((centre.x + reach - ORIGIN.x) * SCALE) + 1):
			var local := ((Vector2(x, y) + Vector2.ONE * 0.5) / SCALE + ORIGIN - centre).rotated(-angle)
			if absf(local.x) < building.width / 2.0 + 0.4 and absf(local.y) < building.depth / 2.0 + 0.4:
				built[y * COLUMNS + x] = 1


static func _flat(point: Array) -> Vector2:
	return Vector2(point[0], point[1])
