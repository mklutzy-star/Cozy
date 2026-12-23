class_name MenuView
extends Control
## Draws the menu: the church, which drifts a little and has birds round its spire, the Play
## button, and the bar with its words while the game gets ready.
##
## The church is a picture taken in the game, from the street below the lychgate. To take
## it again after the church has changed, see docs/research/menu.md.

const PICTURE := "res://menu/church.jpg"
## The colours of the game's buttons (Hud) and the two types of the book (BookPrint). They
## are named again here: to name those scripts would read most of the game in before the
## menu could be shown, and the menu is there so that nobody waits at a black screen.
const CREAM := Color("f3eee0")
const INK := Color("1b2236")
const NIGHT := Color(0.106, 0.133, 0.212, 0.78)
const SEA := Color("12262b")
const TYPE: Font = preload("res://magic/book/fell.ttf")
const HAND: Font = preload("res://magic/book/fell_italic.ttf")
## Where things are in the picture, in its own pixels: the top of the spire, the lantern
## of the other tower, and the way in under the lychgate.
const SPIRE := Vector2(860, 156)
const LANTERN := Vector2(1600, 226)
const GATE := Vector2(800, 930)
## How much closer than the whole picture it is seen, how far it drifts, and how much
## closer it comes after Play.
const CLOSE := 1.045
const DRIFTS := 0.006
const COMES_IN := 0.1
const BIRDS := 6
## Steps a second for what moves in it, as for every other effect in the game.
const STEPS := 14.0
const BUTTON := 62.0
const BAR := Vector2(430.0, 18.0)
const BLOCKS := 26
const WORDS := {
	Menu.Step.READING: "Loading the island and the town",
	Menu.Step.SETTING_OUT: "Setting out the town",
	Menu.Step.WARMING: "Getting the magic ready",
	Menu.Step.OPENING: "Ready",
	Menu.Step.FAILED: "The game could not be loaded. Tap to try again.",
}

var menu: Menu
var is_pressed := false: set = _set_pressed

## Loaded here and not kept by the script, so that it goes when the menu does. It is as big
## as the screen of a tablet, which is far bigger than anything else the game draws.
var _picture: Texture2D = load(PICTURE)
var _age := 0.0
## How far it has come in towards the gate since Play, from 0 to 1.
var _came_in := 0.0
var _glow := TextureRect.new()


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR
	# The lamp in the lantern, which is never quite still.
	var light := GradientTexture2D.new()
	light.gradient = Gradient.new()
	light.gradient.colors = PackedColorArray([Color(1.0, 0.82, 0.42, 0.55), Color(1.0, 0.7, 0.3, 0.0)])
	light.fill = GradientTexture2D.FILL_RADIAL
	light.fill_from = Vector2(0.5, 0.5)
	light.fill_to = Vector2(1.0, 0.5)
	light.width = 64
	light.height = 64
	_glow.texture = light
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.mouse_filter = MOUSE_FILTER_IGNORE
	var adds := CanvasItemMaterial.new()
	adds.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = adds
	add_child(_glow)


func _set_pressed(value: bool) -> void:
	is_pressed = value
	queue_redraw()


## How big the picture of the church is, in its own pixels.
func picture_size() -> Vector2:
	return _picture.get_size()


## The part of it that is on the screen now.
func part_seen() -> Rect2:
	return _seen()


## Where the middle of the Play button is.
func button() -> Vector2:
	return _button()


## Whether a finger at this place is on the Play button.
func is_on_play(at: Vector2) -> bool:
	return at.distance_to(_button()) < BUTTON * 1.15


func _process(delta: float) -> void:
	_age += delta
	if menu.step != Menu.Step.WAITING and menu.step != Menu.Step.FAILED:
		_came_in = minf(_came_in + delta / 6.0, 1.0)
	var seen := _seen()
	var wide := 190.0 * size.x / seen.size.x * (0.92 + 0.08 * sin(floorf(_age * STEPS) * 12.9898))
	_glow.size = Vector2.ONE * wide
	_glow.position = _on_screen(LANTERN, seen) - _glow.size / 2.0
	queue_redraw()


## The part of the picture that is seen now, in its own pixels.
func _seen() -> Rect2:
	var whole := Vector2(_picture.get_size())
	var nearer := ease(_came_in, -2.0)
	var covers := maxf(size.x / whole.x, size.y / whole.y) * (CLOSE + 0.012 * sin(_age * 0.11) + COMES_IN * nearer)
	var part := size / covers
	var middle := whole / 2.0 + Vector2(sin(_age * 0.07), cos(_age * 0.05)) * whole.x * DRIFTS
	middle = middle.lerp(GATE, 0.45 * nearer)
	return Rect2((middle - part / 2.0).clamp(Vector2.ZERO, whole - part), part)


## Where a place in the picture is on the screen.
func _on_screen(place: Vector2, seen: Rect2) -> Vector2:
	return (place - seen.position) * size / seen.size


func _button() -> Vector2:
	return Vector2(size.x / 2.0, size.y - 122.0)


func _draw() -> void:
	var seen := _seen()
	draw_texture_rect_region(_picture, Rect2(Vector2.ZERO, size), seen)
	_draw_birds(seen)
	# Darker towards the bottom, so that what is written there can be read.
	var low := size.y * 0.52
	draw_polygon(
		[Vector2(0, low), Vector2(size.x, low), size, Vector2(0, size.y)],
		[Color(SEA, 0.0), Color(SEA, 0.0), Color(SEA, 0.78), Color(SEA, 0.78)])
	_draw_title()
	if menu.step == Menu.Step.WAITING:
		_draw_button()
	else:
		_draw_bar()


## Rooks that wheel round the spire, each a line with a bend in it.
func _draw_birds(seen: Rect2) -> void:
	var time := floorf(_age * STEPS) / STEPS
	var by := size.x / seen.size.x
	for n in BIRDS:
		var turn := time * (0.42 - 0.035 * n) + n * 1.9
		var wide := 170.0 + 42.0 * n
		var near := 0.75 + 0.25 * sin(turn)
		var at := _on_screen(SPIRE + Vector2(cos(turn) * wide, sin(turn) * wide * 0.26 - 24.0 * (n % 3) + 96.0), seen)
		var span := 15.0 * near * by
		var beat := sin(time * 7.0 + n * 2.4)
		var lean := -sin(turn) * 0.35
		var wings: PackedVector2Array = [Vector2(-span, -span * 0.55 * beat).rotated(lean), Vector2(0, span * 0.12), Vector2(span, -span * 0.55 * beat).rotated(lean)]
		for k in wings.size():
			wings[k] += at
		draw_polyline(wings, Color(INK, 0.82), maxf(2.2 * near * by, 1.2), true)


## The game's name, once it has one in the project's settings.
func _draw_title() -> void:
	var title := ProjectSettings.get_setting("application/config/name", "") as String
	if title == "" or title == "New Game":
		return
	_write(title, Vector2(56, 96), size.x * 0.5, 72, TYPE, HORIZONTAL_ALIGNMENT_LEFT)


func _draw_button() -> void:
	var middle := _button()
	draw_circle(middle, BUTTON, CREAM if is_pressed else NIGHT, true, -1.0, true)
	draw_arc(middle, BUTTON - 2.0, 0, TAU, 56, Color(CREAM, 0.85), 2.4, true)
	draw_arc(middle, BUTTON - 8.0, 0, TAU, 56, Color(CREAM, 0.35), 1.3, true)
	_line("Play", middle - Vector2(BUTTON, 2.0), BUTTON * 2.0, 34, INK if is_pressed else CREAM, TYPE, HORIZONTAL_ALIGNMENT_CENTER)


## A row of blocks that fill one after another, with what is being done over it and how
## much of it is done beside it.
func _draw_bar() -> void:
	var middle := _button()
	var corner := middle - BAR / 2.0
	_write(WORDS[menu.step], Vector2(0, middle.y - 44.0), size.x, 27, HAND, HORIZONTAL_ALIGNMENT_CENTER)
	if menu.step == Menu.Step.FAILED:
		return
	draw_rect(Rect2(corner - Vector2(5, 5), BAR + Vector2(10, 10)), NIGHT)
	draw_rect(Rect2(corner - Vector2(5, 5), BAR + Vector2(10, 10)), Color(CREAM, 0.6), false, 1.5)
	var each := BAR.x / BLOCKS
	for n in BLOCKS:
		var full := clampf(menu.done * BLOCKS - n, 0.0, 1.0)
		draw_rect(Rect2(corner + Vector2(each * n + 1.5, 0), Vector2(each - 3.0, BAR.y)), Color(CREAM, 0.12 + 0.88 * floorf(full * 4.0) / 4.0))
	_write("%d%%" % roundi(menu.done * 100.0), Vector2(middle.x + BAR.x / 2.0 + 18.0, middle.y), 90.0, 22, TYPE, HORIZONTAL_ALIGNMENT_LEFT)


## Cream letters with a shadow, so that they can be read on stone and on sky.
func _write(text: String, at: Vector2, wide: float, points: int, type: Font, align: HorizontalAlignment) -> void:
	_line(text, at + Vector2(0, 2.5), wide, points, Color(SEA, 0.8), type, align)
	_line(text, at, wide, points, CREAM, type, align)


## One line of text round a height, made smaller if it is too wide, as the book prints it.
func _line(text: String, at: Vector2, wide: float, points: int, color: Color, type: Font, align: HorizontalAlignment) -> void:
	while points > 10 and type.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > wide:
		points -= 1
	draw_string(type, at + Vector2(0, points * 0.3), text, align, wide, points, color)
