class_name PageInk
extends RefCounted
## The drawing on a page as small pictures: one that shaders read, and one for a slot
## of the hotbar.

const SIDE := 128
const SLOT := 96
const PAPER := Color("e6dcc0")


## Red is the ink, green how near a line is, and blue the order the lines were drawn in.
static func for_shader(marks: Array[Dictionary]) -> Image:
	var ink := PackedByteArray()
	var order := PackedByteArray()
	ink.resize(SIDE * SIDE)
	order.resize(SIDE * SIDE)
	var lines := PageSheet.lines(marks)
	for n in lines.size():
		_draw(lines[n], func(at: Vector2i, along: float) -> void:
			for k in 4:
				@warning_ignore("integer_division")
				var dot := at + Vector2i(k % 2, k / 2)
				if dot.x >= 0 and dot.y >= 0 and dot.x < SIDE and dot.y < SIDE:
					ink[dot.y * SIDE + dot.x] = 255
					order[dot.y * SIDE + dot.x] = int(255.0 * (n + along) / lines.size()), SIDE, PagePlan.EDGE)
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


## Which mark is nearest to each spot of the page: its colour, and in the alpha which
## element it is, from 1 of 9 for the first. Symbols and the ring are 0.
static func for_colors(marks: Array[Dictionary], rest: Color) -> Image:
	const ACROSS := 32
	var picture := Image.create_empty(ACROSS, ACROSS, false, Image.FORMAT_RGBA8)
	for y in ACROSS:
		for x in ACROSS:
			var at := (Vector2(x + 0.5, y + 0.5) / ACROSS * 2.0 - Vector2.ONE) * PagePlan.EDGE
			var color := Color(rest, 0.0)
			# The ring runs at 1.
			var least := absf(at.length() - 1.0)
			for mark in marks:
				var off := at.distance_to(mark.at)
				if off < least:
					least = off
					var which := Ball.ELEMENTS.find(mark.id)
					color = Color(PageMarks.color(mark.id), (which + 1) / 9.0) if which >= 0 else Color(rest, 0.0)
			picture.set_pixel(x, y, color)
	return picture


## The page as it looks in a slot: its marks in ink over spots of their colours.
static func for_slot(marks: Array[Dictionary]) -> Texture2D:
	var page := Image.create_empty(SLOT, SLOT, false, Image.FORMAT_RGBA8)
	page.fill_rect(Rect2i(6, 0, SLOT - 12, SLOT), PAPER)
	page.fill_rect(Rect2i(6, 0, 3, SLOT), PAPER.darkened(0.3))
	var elements := marks.filter(func(mark: Dictionary) -> bool: return PageMarks.is_element(mark.id))
	# Symbols outside the ring need room too.
	var edge := 1.12
	for mark in marks:
		edge = maxf(edge, maxf(absf(mark.at.x), absf(mark.at.y)) + 0.14)
	var reach := (PageSheet.seats(elements.size()).half as float) * 1.25 * SLOT / 2.0 / edge
	for mark: Dictionary in elements:
		var middle: Vector2 = (mark.at / edge + Vector2.ONE) * SLOT / 2.0
		var color := PageMarks.color(mark.id, "wash").lerp(PAPER, 0.25)
		for y in range(int(middle.y - reach), int(middle.y + reach) + 1):
			var half := sqrt(maxf(reach * reach - (y - middle.y) ** 2, 0.0))
			page.fill_rect(Rect2i(int(middle.x - half), y, int(half * 2.0), 1), color)
	for line in PageSheet.lines(marks):
		_draw(line, func(at: Vector2i, _along: float) -> void: page.fill_rect(Rect2i(at, Vector2i(2, 2)), Hud.INK), SLOT, edge)
	return ImageTexture.create_from_image(page)


## Calls `dot` for every pixel of a line, with how far along it that is.
static func _draw(line: PackedVector2Array, dot: Callable, side: int, edge: float) -> void:
	for n in range(1, line.size()):
		var steps := maxi(ceili(line[n - 1].distance_to(line[n]) / edge * side / 2.0), 1)
		for k in steps + 1:
			var at := (line[n - 1].lerp(line[n], float(k) / steps) / edge + Vector2.ONE) * side / 2.0
			dot.call(Vector2i(at) - Vector2i.ONE, (n - 1 + float(k) / steps) / line.size())
