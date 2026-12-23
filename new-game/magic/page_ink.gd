class_name PageInk
extends RefCounted
## The line on a page as small pictures: one that shaders read, and one for a slot of
## the hotbar.

const SIDE := 128
const SLOT := 96
const PAPER := Color("e6dcc0")
## How the ink of each element leaves the page as its spell is cast, for
## page_ink.gdshader. The others break up into specks.
const LEAVES := {"fire": 1, "earth": 2, "water": 3, "nature": 4, "air": 5, "lightning": 6}


## Where the marks of a line go on a square page from -1 to 1, in rows: [middle, half
## the size] for each.
static func places(many: int) -> Array[Array]:
	var across := 1 if many <= 1 else 2 if many <= 4 else 3 if many <= 9 else 4
	var rows := ceili(many / float(across))
	var cell := 1.7 / maxi(across, rows)
	var all: Array[Array] = []
	for n in many:
		@warning_ignore("integer_division")
		var row := n / across
		# A last row that isn't full stands in the middle.
		var in_row := mini(many - row * across, across)
		all.append([Vector2((n % across - (in_row - 1) / 2.0) * cell, (row - (rows - 1) / 2.0) * cell), cell * 0.36])
	return all


## Red is the ink, green how near a line is, and blue the order the lines were drawn in.
static func for_shader(marks: Array[String]) -> Image:
	var ink := PackedByteArray()
	var order := PackedByteArray()
	ink.resize(SIDE * SIDE)
	order.resize(SIDE * SIDE)
	var lines: Array[PackedVector2Array] = []
	var spots := places(marks.size())
	for n in marks.size():
		for outline in LineMarks.outlines(marks[n]):
			lines.append(Transform2D(0.0, Vector2.ONE * (spots[n][1] as float), 0.0, spots[n][0]) * outline)
	for n in lines.size():
		_draw(lines[n], func(at: Vector2i, along: float) -> void:
			for k in 4:
				@warning_ignore("integer_division")
				var dot := at + Vector2i(k % 2, k / 2)
				if dot.x >= 0 and dot.y >= 0 and dot.x < SIDE and dot.y < SIDE:
					ink[dot.y * SIDE + dot.x] = 255
					order[dot.y * SIDE + dot.x] = int(255.0 * (n + along) / lines.size()), SIDE)
	var near := Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_L8, ink)
	near.resize(22, 22, Image.INTERPOLATE_BILINEAR)
	near.resize(SIDE, SIDE, Image.INTERPOLATE_CUBIC)
	var close := near.get_data()
	var all := PackedByteArray()
	all.resize(SIDE * SIDE * 3)
	for n in SIDE * SIDE:
		all[n * 3] = ink[n]
		all[n * 3 + 1] = close[n]
		all[n * 3 + 2] = order[n]
	return Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGB8, all)


## Which mark is nearest to each spot of the page: its colour, and in the alpha how its
## ink leaves, from LEAVES, as so many ninths. The marks that aren't elements have the
## colour `rest`.
static func for_colors(marks: Array[String], rest: Color) -> Image:
	const ACROSS := 32
	var picture := Image.create_empty(ACROSS, ACROSS, false, Image.FORMAT_RGBA8)
	var spots := places(marks.size())
	for y in ACROSS:
		for x in ACROSS:
			var at := Vector2(x + 0.5, y + 0.5) / ACROSS * 2.0 - Vector2.ONE
			var color := Color(rest, 0.0)
			var least := INF
			for n in marks.size():
				var off := at.distance_to(spots[n][0])
				if off < least:
					least = off
					color = Color(LineMarks.color(marks[n]), (LEAVES.get(marks[n], 0) as int) / 9.0) if LineMarks.is_element(marks[n]) else Color(rest, 0.0)
			picture.set_pixel(x, y, color)
	return picture


## The page as it looks in a slot: its marks in their colours, on paper.
static func for_slot(marks: Array[String]) -> Texture2D:
	var page := Image.create_empty(SLOT, SLOT, false, Image.FORMAT_RGBA8)
	page.fill_rect(Rect2i(6, 0, SLOT - 12, SLOT), PAPER)
	page.fill_rect(Rect2i(6, 0, 3, SLOT), PAPER.darkened(0.3))
	var spots := places(marks.size())
	for n in marks.size():
		var middle: Vector2 = Vector2(SLOT / 2.0 + 1.0, SLOT / 2.0) + (spots[n][0] as Vector2) * Vector2(40.0, 44.0)
		LineMarks.paint(page, marks[n], middle, (spots[n][1] as float) * 44.0, Hud.INK)
	return ImageTexture.create_from_image(page)


## Calls `dot` for every pixel of a line, with how far along it that is. The line's
## points are from -1 to 1.
static func _draw(line: PackedVector2Array, dot: Callable, side: int) -> void:
	for n in range(1, line.size()):
		var steps := maxi(ceili(line[n - 1].distance_to(line[n]) * side / 2.0), 1)
		for k in steps + 1:
			var at := (line[n - 1].lerp(line[n], float(k) / steps) + Vector2.ONE) * side / 2.0
			dot.call(Vector2i(at) - Vector2i.ONE, (n - 1 + float(k) / steps) / line.size())
