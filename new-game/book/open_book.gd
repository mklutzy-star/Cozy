class_name OpenBook
extends Control
## The detective's book, lying open over the screen. Its pages are empty: they wait for the
## new magic. Leaves turn at the foot of a page, and it opens again where it was shut.

signal closed

const LEATHER := preload("res://book/leather.png")
## So many leaves are in it, each with a page on both sides.
const LEAVES := 48
## Room for the cover round the two pages, across and down.
const COVER := Vector2(30, 20)
## Leather pixels are this big, like those of the pages.
const GRAIN := 5.0
const BRASS := Color("c7a357")
const RISES_IN := 0.3
## How dark the pages are as they bend down into the spine: [pixels away, dark].
const SPINE := [[0.0, 0.62], [7.0, 0.36], [26.0, 0.17], [64.0, 0.06], [120.0, 0.0]]

## How many leaves have been turned over to the left.
var turned := 0

var _book := Control.new()
var _cover := Control.new()
var _left := BookLeaf.new(0, true)
var _right := BookLeaf.new(1, false)
var _turning := PageTurn.new()
var _bends := Control.new()
var _leave := InkButton.new("Close", 38.0)
var _back := LeafArrow.new(-1)
var _next := LeafArrow.new(1)
## Size of one page.
var _page := Vector2.ZERO
var _moving: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for part: Control in [self, _book, _cover, _bends]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_book)
	_cover.texture_filter = TEXTURE_FILTER_NEAREST
	_cover.texture_repeat = TEXTURE_REPEAT_ENABLED
	_cover.draw.connect(_draw_cover)
	for part: Control in [_cover, _left, _right, _bends, _leave, _back, _next, _turning]:
		_book.add_child(part)
	_bends.draw.connect(_draw_bends)
	_leave.pressed.connect(closed.emit)
	_back.tapped.connect(turn)
	_next.tapped.connect(turn)
	resized.connect(_arrange)
	_arrange()
	_show_arrows()
	_get_ready()


## The letters are made the first time they are drawn. Doing that now, below the
## screen, keeps the book from stuttering when it first opens.
func _get_ready() -> void:
	_book.position.y = size.y
	self_modulate.a = 0.0
	visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	if _moving == null:
		visible = false


## The book comes up from below.
func open() -> void:
	_rise((size.y - _book.size.y) / 2.0, 1.0)


func close() -> void:
	_rise(size.y, 0.0)
	_moving.chain().tween_callback(hide)


func _rise(to: float, dark: float) -> void:
	if _moving:
		_moving.kill()
	if not visible:
		_book.position.y = size.y
		self_modulate.a = 0.0
		visible = true
	_moving = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if dark else Tween.EASE_IN)
	_moving.tween_property(_book, "position:y", to, RISES_IN if dark else RISES_IN * 0.7)
	_moving.tween_property(self, "self_modulate:a", dark, RISES_IN * 0.7)


## Turns a leaf to the left, or one back to the right.
func turn(way: int) -> void:
	if turned + way < 0 or turned + way > LEAVES:
		return
	_turning.finish()
	turned += way
	var before := _right
	_right = BookLeaf.new(turned * 2 + 1 if turned < LEAVES else 0, false)
	_right.position = before.position
	_right.size = before.size
	_book.add_child(_right)
	_book.move_child(_right, before.get_index() + 1)
	_left.number = turned * 2
	_turning.turn(before, _right, way > 0)
	_show_arrows()


func _show_arrows() -> void:
	_back.visible = turned > 0
	_next.visible = turned < LEAVES


# --- The book itself --------------------------------------------------------------------

func _arrange() -> void:
	_page.x = minf(size.x / 2.0 - COVER.x, (size.y - COVER.y * 2.0) * 0.82)
	_page.y = minf(size.y - COVER.y * 2.0, _page.x * 1.42)
	_book.size = Vector2(_page.x * 2.0, _page.y)
	_book.position = (size - _book.size) / 2.0
	for part: Control in [_cover, _bends]:
		part.size = _book.size
	_turning.finish()
	for part: Control in [_left, _right, _turning]:
		part.size = _page
		part.position = Vector2(0.0 if part == _left else _page.x, 0)
	_leave.position = Vector2(_page.x * 2.0 - _leave.size.x - 12.0, 14)
	_back.position = Vector2(10.0, _page.y - LeafArrow.LARGE.y - 8.0)
	_next.position = Vector2(_page.x * 2.0 - LeafArrow.LARGE.x - 10.0, _back.position.y)
	for part: Control in [_cover, _bends]:
		part.queue_redraw()


## The world behind the book is dimmed.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.06, 0.62))


func _draw_cover() -> void:
	var board := Rect2(Vector2.ZERO, _cover.size).grow_individual(COVER.x - 6.0, COVER.y - 5.0, COVER.x - 6.0, COVER.y - 5.0)
	_cover.draw_rect(Rect2(board.position + Vector2(5, 7), board.size), Color(0, 0, 0, 0.4))
	_cover.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * GRAIN)
	_cover.draw_texture_rect(LEATHER, Rect2(board.position / GRAIN, board.size / GRAIN), true)
	_cover.draw_set_transform(Vector2.ZERO)
	_cover.draw_rect(board.grow(-1.5), Color("1d100b"), false, 3.0)
	_cover.draw_rect(board.grow(-5.5), Color(BRASS, 0.55), false, 1.6)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_draw_corner(board.get_center() + board.size * corner / 2.0, corner)
	# The edges of all the leaves underneath.
	for n in range(4, 0, -1):
		_cover.draw_rect(Rect2(Vector2(-3.5 * n, -0.5 * n), _cover.size + Vector2(7.0, 2.6) * n), Color("b69a68") if n % 2 else Color("e3d3aa"))


## A worn brass corner, folded over the edge of the board.
func _draw_corner(tip: Vector2, way: Vector2) -> void:
	var along := Vector2(-way.x * 104.0, 0)
	var down := Vector2(0, -way.y * 104.0)
	_cover.draw_colored_polygon([tip, tip + along, tip + down], Color("7d6231"))
	_cover.draw_colored_polygon([tip, tip + along * 0.95, tip + down * 0.95], BRASS)
	_cover.draw_line(tip + along * 0.9 - Vector2(0, way.y * 3.0), tip - way * 3.0, Color("f0d68e"), 2.0)
	_cover.draw_circle(tip + along * 0.74 - Vector2(0, way.y * 8.0), 3.4, Color("7d6231"))
	_cover.draw_circle(tip + down * 0.74 - Vector2(way.x * 11.0, 0), 3.4, Color("7d6231"))


func _draw_bends() -> void:
	var tall := _page.y
	for way: float in [-1.0, 1.0]:
		for n in SPINE.size() - 1:
			var near := Vector2(_page.x + SPINE[n][0] * way, 0)
			var far := Vector2(_page.x + SPINE[n + 1][0] * way, 0)
			var dark := Color(PageTurn.SHADOW, SPINE[n][1])
			var next := Color(PageTurn.SHADOW, SPINE[n + 1][1])
			_bends.draw_primitive([near, far, far + Vector2(0, tall), near + Vector2(0, tall)], [dark, next, next, dark], [])
	# The thread that sews the leaves together shows in the fold.
	for n in 4:
		var high := tall * (0.13 + 0.235 * n)
		_bends.draw_line(Vector2(_page.x, high), Vector2(_page.x, high + tall * 0.075), Color("d3c295"), 2.2)
