class_name LineMarks
extends RefCounted
## The thirteen signs of a page with a line: what each looks like and is called. It is
## all in marks.json, in the order the book shows them. In the book each is a picture of
## the sign as a broad pen drew it. Everywhere else it is the same sign in plain lines,
## which can be drawn in any colour and at any size.

const FILE := "res://magic/seven/marks.json"
## The pictures of the signs, one for each, from the lore thread.
const PICTURES := "res://magic/seven/marks/%s.png"
## How much of half a picture a sign takes up. Its points reach from -1 to 1, and the
## picture has a margin round that for the width of the pen.
const IN_PICTURE := 230.0 / 256.0
## How thick a sign's line is, as a share of half its size.
const LINE := 0.17
## Half the size of a sign on a square, as a share of that square.
const ON_A_SQUARE := 0.3

static var _all: Dictionary = {}
static var _shapes: Dictionary[String, Array] = {}
static var _pictures: Dictionary[String, Texture2D] = {}


static func ids() -> Array[String]:
	var all: Array[String] = []
	all.assign(_read().keys())
	return all


## Those of one kind: "how", "element" or "more".
static func of_kind(kind: String) -> Array[String]:
	return ids().filter(func(id: String) -> bool: return _read()[id].kind == kind)


static func facts(id: String) -> Dictionary:
	return _read().get(id, {})


static func title(id: String) -> String:
	return facts(id).get("name", "")


static func is_element(id: String) -> bool:
	return facts(id).get("kind", "") == "element"


## An element's colour in the world: its light, its flash and its dial.
static func color(id: String) -> Color:
	return Color(facts(id).get("color", "2b2230") as String)


## The colour of the pen that drew it.
static func ink(id: String) -> Color:
	return Color(facts(id).get("ink_colour", "2b2230") as String)


## The sign as the pen drew it, or null if nobody has drawn it yet.
static func picture(id: String) -> Texture2D:
	if not _pictures.has(id):
		var file := PICTURES % id
		_pictures[id] = load(file) as Texture2D if ResourceLoader.exists(file) else null
	return _pictures[id]


## Half the size of a sign that sits on a square this wide.
static func reach(square: float) -> float:
	return square * ON_A_SQUARE


## What it is made of: {points, closed, fill, ink, tint, dot}, with every point from -1
## to 1, y down.
static func shapes(id: String) -> Array[Dictionary]:
	if not _shapes.has(id):
		var all: Array[Dictionary] = []
		for one: Dictionary in facts(id).get("shapes", []):
			var points := PackedVector2Array()
			for point: Array in one.points:
				points.append(Vector2(point[0], point[1]))
			all.append({points = points, closed = one.get("closed", false), fill = one.get("fill", false), ink = one.get("ink", 1.0), tint = one.get("tint", 0.0), dot = one.get("dot", 0.0)})
		_shapes[id] = all
	var those: Array[Dictionary] = []
	those.assign(_shapes[id])
	return those


## Its lines alone, for pictures that only need to know where the ink is. A dot is a
## line of one point: where it is. `dots` has how big each is.
static func outlines(id: String) -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	for shape in shapes(id):
		lines.append(_path(shape, Vector2.ZERO, 1.0))
	return lines


## The radius of each of its shapes that is a dot, and 0 for those that are lines, in
## the order of `outlines`.
static func dots(id: String) -> PackedFloat32Array:
	var sizes := PackedFloat32Array()
	for shape in shapes(id):
		sizes.append(shape.dot)
	return sizes


## Draws it as it stands in the book: the pen's own picture of it. `reach` is half the
## size of the sign. A `clear` under 1 makes it faint. A sign that nobody has drawn a
## picture of yet is drawn in plain lines, in the colour of its pen.
static func draw_inked(on: CanvasItem, id: String, middle: Vector2, its_reach: float, clear := 1.0) -> void:
	var drawn := picture(id)
	if drawn == null:
		draw(on, id, middle, its_reach, clear, ink(id))
		return
	var half := Vector2.ONE * its_reach / IN_PICTURE
	on.draw_texture_rect(drawn, Rect2(middle - half, half * 2.0), false, Color(1, 1, 1, clear))


## Draws it in plain lines of one colour, with flat colour inside any shape that is
## filled. `reach` is half its size. A `clear` under 1 makes it faint: it goes towards
## the colour of the paper, not see-through, so that lines which cross don't show through
## each other.
static func draw(on: CanvasItem, id: String, middle: Vector2, its_reach: float, clear := 1.0, its_ink := BookPrint.BLACK, paper := BookPrint.PAPER) -> void:
	var wide := LINE * its_reach
	var inside := paper.lerp(color(id), clear)
	var black := paper.lerp(its_ink, clear)
	var all := shapes(id)
	# Signs made of crossing arms get all their ink first, so that no arm's edge cuts
	# across another.
	var together: bool = facts(id).get("together", false)
	for turn in 2 if together else 1:
		for shape in all:
			var path := _path(shape, middle, its_reach)
			var its_wide: float = shape.ink * wide
			if shape.dot > 0.0:
				on.draw_circle(path[0], shape.dot * its_reach, black, true, -1.0, true)
				continue
			if not together or turn == 0:
				if shape.fill:
					on.draw_colored_polygon(path.slice(0, -1), inside)
				_stroke(on, path, black, its_wide)
			if shape.tint > 0.0 and (not together or turn == 1):
				_stroke(on, path, inside, shape.tint * wide)


## The same in the pixels of a picture, with hard edges, in the colour of its pen.
static func paint(onto: Image, id: String, middle: Vector2, its_reach: float) -> void:
	var wide := maxf(LINE * its_reach, 1.0)
	var its_ink := ink(id)
	var all := shapes(id)
	var together: bool = facts(id).get("together", false)
	for turn in 2 if together else 1:
		for shape in all:
			var path := _path(shape, middle, its_reach)
			if shape.dot > 0.0:
				_paint_line(onto, PackedVector2Array([path[0], path[0]]), maxf(shape.dot * its_reach * 2.0, wide), its_ink)
				continue
			if not together or turn == 0:
				if shape.fill:
					_paint_inside(onto, path, color(id))
				_paint_line(onto, path, shape.ink * wide, its_ink)
			if shape.tint > 0.0 and (not together or turn == 1):
				_paint_line(onto, path, shape.tint * wide, color(id))


## A shape's points on the page. A closed one ends where it began.
static func _path(shape: Dictionary, middle: Vector2, its_reach: float) -> PackedVector2Array:
	var path := PackedVector2Array()
	for point: Vector2 in shape.points:
		path.append(middle + point * its_reach)
	if shape.closed:
		path.append(path[0])
	return path


## An even line with round ends and corners.
static func _stroke(on: CanvasItem, path: PackedVector2Array, color_of_it: Color, wide: float) -> void:
	on.draw_polyline(path, color_of_it, wide, true)
	# Curves have so many points that their corners don't show.
	for corner in path if path.size() < 10 else PackedVector2Array([path[0], path[-1]]):
		on.draw_circle(corner, wide / 2.0, color_of_it, true, -1.0, true)


static func _paint_inside(onto: Image, path: PackedVector2Array, color_of_it: Color) -> void:
	var box := _box(onto, path, 0.0)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), path):
				onto.set_pixel(x, y, color_of_it)


static func _paint_line(onto: Image, path: PackedVector2Array, wide: float, color_of_it: Color) -> void:
	var box := _box(onto, path, wide / 2.0 + 1.0)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var spot := Vector2(x + 0.5, y + 0.5)
			for n in range(1, path.size()):
				if Geometry2D.get_closest_point_to_segment(spot, path[n - 1], path[n]).distance_to(spot) <= wide / 2.0:
					onto.set_pixel(x, y, color_of_it)
					break


## The pixels of a picture that a path can touch.
static func _box(onto: Image, path: PackedVector2Array, more: float) -> Rect2i:
	var box := Rect2(path[0], Vector2.ZERO)
	for point in path:
		box = box.expand(point)
	return Rect2i(box.grow(more + 1.0)).intersection(Rect2i(Vector2i.ZERO, onto.get_size()))


static func _read() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(FILE)).marks
	return _all
