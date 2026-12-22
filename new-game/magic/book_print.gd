class_name BookPrint
extends RefCounted
## How the book of marks is made: its paper, its type, its inks and its quill.

const TYPE: Font = preload("res://magic/book/fell.ttf")
const HAND: Font = preload("res://magic/book/fell_italic.ttf")
const PAGE := preload("res://magic/book/page.png")
const WASH := preload("res://magic/book/wash.png")
const BLACK := Color("2b2230")
const RED := Color("a03022")
const PAPER := Color("e6d7ad")
## The quill's line, at its thinnest and thickest, and the slant of its nib.
const THIN := 4.4
const THICK := 8.6
const NIB := 0.75


## One line of text round a height, made smaller if it is too wide.
static func line(on: CanvasItem, text: String, at: Vector2, width: float, points: int, color := BLACK, font := TYPE, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	while points > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > width:
		points -= 1
	on.draw_string(font, at + Vector2(0, points * 0.3), text, align, width, points, color)


## A paragraph from the top down. Returns where it ends.
static func lines(on: CanvasItem, text: String, at: Vector2, width: float, points: int, color := BLACK, font := TYPE, align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	on.draw_multiline_string(font, at + Vector2(0, font.get_ascent(points)), text, align, width, points, -1, color)
	return at.y + font.get_multiline_string_size(text, align, width, points).y


## A heading between two printer's rules.
static func ruled(on: CanvasItem, text: String, at: Vector2, width: float, points: int) -> void:
	line(on, text, at, width, points)
	var half := TYPE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x / 2.0 + 16.0
	var middle := at + Vector2(width / 2.0, 0)
	for way: float in [-1.0, 1.0]:
		on.draw_line(middle + Vector2(half * way, 0), middle + Vector2(width / 2.0 * way, 0), Color(BLACK, 0.6), 1.5, true)


## Words that follow a circle, read along its top or along its bottom.
static func round_line(on: CanvasItem, text: String, middle: Vector2, radius: float, points: int, color: Color, along_top := false) -> void:
	var way := 1.0 if along_top else -1.0
	var from := -HAND.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x / 2.0
	for letter in text:
		var wide := HAND.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		var turn := way * (from + wide / 2.0) / radius
		on.draw_set_transform(middle + (Vector2.UP if along_top else Vector2.DOWN).rotated(turn) * radius, turn)
		on.draw_string(HAND, Vector2(-wide / 2.0, points * 0.3), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)
		from += wide
	on.draw_set_transform(Vector2.ZERO)


## A symbol as it is printed: even lines with round ends. `reach` is half its size.
static func strokes(on: CanvasItem, lines_of_it: Array[PackedVector2Array], middle: Vector2, reach: float, color: Color, wide: float) -> void:
	for stroke in lines_of_it:
		var path := PackedVector2Array()
		for point in stroke:
			path.append(middle + point * reach)
		on.draw_polyline(path, color, wide, true)
		for corner in path if path.size() < 12 else PackedVector2Array([path[0], path[-1]]):
			on.draw_circle(corner, wide / 2.0, color, true, -1.0, true)


## Lines as a cut quill draws them, thick one way and thin the other, by a hand that
## isn't quite steady. `much` is how much of them is there so far. Returns where the
## quill has got to.
static func quill(on: CanvasItem, lines_of_it: Array[PackedVector2Array], reach: float, color: Color, much := 1.0) -> Vector2:
	var paths: Array[PackedVector2Array] = []
	var left := 0.0
	for stroke in lines_of_it:
		var path := _by_hand(stroke, reach)
		paths.append(path)
		for n in range(1, path.size()):
			left += path[n - 1].distance_to(path[n])
	left *= much
	var pen := Vector2.ZERO
	for path in paths:
		var wide := 0.0
		for n in range(1, path.size()):
			if left <= 0.0:
				return pen
			var from := path[n - 1]
			var step := from.distance_to(path[n])
			pen = from.lerp(path[n], minf(left / maxf(step, 0.001), 1.0))
			left -= step
			var nib := lerpf(THIN, THICK, absf(sin((path[n] - from).angle() + NIB)))
			wide = nib if wide == 0.0 else lerpf(wide, nib, 0.4)
			on.draw_line(from, pen, color, wide, true)
			on.draw_circle(pen, wide / 2.0, color, true, -1.0, true)
			if n == 1:
				on.draw_circle(from, wide / 2.0, color, true, -1.0, true)
	return pen


## A line in short steps, each a little off.
static func _by_hand(stroke: PackedVector2Array, reach: float) -> PackedVector2Array:
	var path := PackedVector2Array([stroke[0] * reach])
	for n in range(1, stroke.size()):
		var steps := maxi(ceili(stroke[n - 1].distance_to(stroke[n]) * reach / 7.0), 1)
		for k in range(1, steps + 1):
			var at := stroke[n - 1].lerp(stroke[n], float(k) / steps) * reach
			path.append(at + Vector2(sin(at.y * 0.13 + at.x * 0.07), cos(at.x * 0.11 - at.y * 0.05)) * 0.9)
	return path


## The quill itself, with its point here.
static func feather(on: CanvasItem, tip: Vector2, clear := 1.0) -> void:
	var up := Vector2(0.58, -0.815)
	var side := up.orthogonal()
	var vane := PackedVector2Array()
	for place: Vector2 in [Vector2(30, 0), Vector2(44, -7), Vector2(68, -11), Vector2(92, -9), Vector2(116, -2), Vector2(110, 7), Vector2(96, 12), Vector2(84, 9), Vector2(76, 14), Vector2(56, 13), Vector2(42, 7)]:
		vane.append(tip + up * place.x + side * place.y)
	var dark := Color(BLACK, 0.75 * clear)
	on.draw_colored_polygon(vane, Color(Color("f1e9d4"), clear))
	vane.append(vane[0])
	on.draw_polyline(vane, dark, 1.6, true)
	on.draw_line(tip + up * 8.0, tip + up * 108.0, Color(Color("a98d5c"), clear), 2.6, true)
	on.draw_line(tip, tip + up * 14.0, dark, 3.2, true)


## A spot of watercolour for behind a drawing.
static func wash(reach: float) -> TextureRect:
	var spot := TextureRect.new()
	spot.texture = WASH
	spot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spot.size = Vector2.ONE * reach * 2.0
	spot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spot.show_behind_parent = true
	spot.use_parent_material = true
	return spot
