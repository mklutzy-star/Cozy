class_name SpellPage
extends Control
## The book of marks, lying open. The left page has the thirteen marks there are. Dragged
## or tapped across, they make a line on the right page, which stays there. After the
## last line there is always an empty page.

signal closed
## The spell on this page is wanted. `is_new` if the quill has only just finished it.
signal taken(page: BookPages.Page, is_new: bool)

const LEATHER := preload("res://magic/book/leather.png")
## Room for the cover round the two pages, across and down.
const COVER := Vector2(30, 20)
## Leather pixels are this big, like those of the pages.
const GRAIN := 5.0
const BRASS := Color("c7a357")
const RISES_IN := 0.3
## Letters of the name at the head of the page, and of the sentence under the line.
const TITLE := 30
const BODY := 28
## Seconds that something else stays there, before it says again what the spell does.
const SAYS_FOR := 3.6
## How dark the pages are as they bend down into the spine: [pixels away, dark].
const SPINE := [[0.0, 0.62], [7.0, 0.36], [26.0, 0.17], [64.0, 0.06], [120.0, 0.0]]

## What they still need before they can draw, in words, or "".
var missing := ""
var sheet: LineSheet:
	get: return _leaf.sheet

var _book := Control.new()
var _cover := Control.new()
var _marks := MarksLeaf.new()
var _leaf := BookLeaf.new(BookPages.Page.new(), 1)
var _turning := PageTurn.new()
var _bends := Control.new()
var _title := Label.new()
var _body := Label.new()
var _clear := InkButton.new("Clear", 35.0)
var _undo := InkButton.new("Undo", 35.0)
var _leave := InkButton.new("Close", 35.0)
var _done := InkButton.new("Done", 40.0)
var _back := LeafArrow.new(-1)
var _next := LeafArrow.new(1)
## Size of one page.
var _page := Vector2.ZERO
var _moving: Tween
var _writing: Tween
var _says_for := 0.0
var _pictures := Callable()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for part: Control in [self, _book, _cover, _bends]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_book)
	_cover.texture_filter = TEXTURE_FILTER_NEAREST
	_cover.texture_repeat = TEXTURE_REPEAT_ENABLED
	_cover.draw.connect(_draw_cover)
	for part: Control in [_cover, _marks, _leaf, _bends, _title, _body, _clear, _undo, _leave, _done, _back, _next, _turning]:
		_book.add_child(part)
	_bends.draw.connect(_draw_bends)
	for text: Label in [_title, _body]:
		text.mouse_filter = MOUSE_FILTER_IGNORE
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.add_theme_color_override("font_color", BookPrint.BLACK)
		text.visible_characters_behavior = TextServer.VC_GLYPHS_LTR
	_title.add_theme_font_override("font", BookPrint.HAND)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body.add_theme_font_override("font", BookPrint.TYPE)
	_body.add_theme_constant_override("line_spacing", -3)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_marks.chosen.connect(_on_chosen)
	_marks.lifted.connect(_on_lifted)
	_marks.dragged.connect(func(at: Vector2) -> void: sheet.carry(at))
	_marks.dropped.connect(func(at: Vector2) -> void:
		sheet.carry(at)
		sheet.let_go())
	_clear.pressed.connect(func() -> void: sheet.clear())
	_undo.pressed.connect(func() -> void: sheet.undo())
	_leave.pressed.connect(closed.emit)
	_done.pressed.connect(_on_done)
	_back.tapped.connect(turn)
	_next.tapped.connect(turn)
	resized.connect(_arrange)
	_follow(_leaf)
	_arrange()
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


func _process(delta: float) -> void:
	if _says_for > 0.0:
		_says_for -= delta
		if _says_for <= 0.0:
			_tell(true)


## The book comes up from below, at the page that was left half made or at an empty
## one.
func open() -> void:
	if sheet.page.is_finished() or sheet.page.is_empty():
		_show(_blank())
	else:
		# There may be more places by now.
		_place_leaf()
	_rise((size.y - _book.size.y) / 2.0, 1.0)
	_tell(true)


func close() -> void:
	sheet.let_go()
	_forget_if_empty(sheet.page)
	BookPages.save()
	_rise(size.y, 0.0)
	_moving.chain().tween_callback(hide)


## A copy of the page that is open, in the same place on the screen.
func copy() -> Control:
	var loose := BookLeaf.new(sheet.page, _leaf.number)
	loose.size = _page
	loose.lay_out()
	loose.position = _book.position + Vector2(_page.x, 0)
	return loose


## Something about what the line makes, for the frame at the foot of the page:
## Callable(line: SpellLine) -> Texture2D. Without one there is no frame.
func show_pictures(from: Callable) -> void:
	_pictures = from
	_tell(false)


## Writes something at the head of the page for a few seconds.
func say(title: String, body: String) -> void:
	_write(title, body, true)
	_says_for = SAYS_FOR + body.length() * 0.02


func _write(title: String, body: String, slowly: bool) -> void:
	if title == _title.text and body == _body.text:
		return
	var wide := BookPrint.HAND.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE).x
	_title.add_theme_font_size_override("font_size", mini(TITLE, int(TITLE * (_title.size.x - 8.0) / maxf(wide, 1.0))))
	_title.text = title
	var points := BODY
	while points > 13 and BookPrint.TYPE.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_CENTER, _body.size.x, points).y + (BookPrint.TYPE.get_height(points) - 3.0) * 0.15 > _body.size.y:
		points -= 1
	_body.add_theme_font_size_override("font_size", points)
	_body.text = body
	if _writing:
		_writing.kill()
	_title.visible_ratio = 1.0
	_body.visible_ratio = 1.0
	if slowly:
		_writing = create_tween().set_parallel()
		_writing.tween_property(_title, "visible_ratio", 1.0, 0.16).from(0.0)
		_writing.tween_property(_body, "visible_ratio", 1.0, 0.3).from(0.0)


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


# --- Putting a line together -----------------------------------------------------------

func _on_chosen(id: String) -> void:
	if _can_draw():
		sheet.add(id)


func _on_lifted(id: String, at: Vector2) -> void:
	if _can_draw():
		sheet.lift(id, at)


func _can_draw() -> bool:
	if missing:
		say("You need %s to draw" % missing, "Look on the market table. You can still take a page that is finished.")
	return missing == ""


func _on_changed() -> void:
	var page := sheet.page
	if not page.is_empty() and not BookPages.all.has(page):
		BookPages.all.append(page)
	BookPages.save()
	_tell(false)
	_show_buttons()


## The quill draws its line under it all. On a page that is finished already, Done only
## brings the spell.
func _on_done() -> void:
	if sheet.is_finishing():
		return
	sheet.let_go()
	if not sheet.page.read(true).is_ready():
		say("It can't be cast yet", "A line needs how it goes, and at least one element.")
	elif sheet.page.is_finished():
		taken.emit(sheet.page, false)
	elif _can_draw():
		sheet.finish()
		_show_buttons()


func _on_finished() -> void:
	BookPages.save()
	_show_buttons()
	taken.emit(sheet.page, true)


## Says what the line on the page would do, with what is being carried over it.
func _tell(slowly: bool) -> void:
	_says_for = 0.0
	var line := SpellLine.read(sheet.line())
	_marks.show_for(line, sheet.places())
	sheet.picture = _pictures.call(line) as Texture2D if _pictures.is_valid() else null
	_write(line.title(), line.says(), slowly)


func _show_buttons() -> void:
	var page := sheet.page
	var at := BookPages.all.find(page)
	_clear.asleep = page.is_empty() or sheet.is_finishing()
	_undo.asleep = page.past.is_empty() or sheet.is_finishing()
	_done.asleep = not page.read(true).is_ready()
	_done.text = "Take" if page.is_finished() else "Done"
	_back.visible = at > 0 or at < 0 and not BookPages.all.is_empty()
	_next.visible = at >= 0


# --- Turning the page -------------------------------------------------------------------

## Goes to the next page, or back to the one before.
func turn(way: int) -> void:
	var at := BookPages.all.find(sheet.page)
	if at < 0:
		at = BookPages.all.size()
	at += way
	if at < 0 or way > 0 and not _next.visible or sheet.is_finishing():
		return
	sheet.let_go()
	var before := _leaf
	var page := BookPages.all[at] if at < BookPages.all.size() else _blank()
	_forget_if_empty(before.sheet.page)
	_show(page, false)
	# The words wait until the paper has gone by.
	_write("", "", false)
	_says_for = PageTurn.TAKES * 0.8
	_turning.turn(before, _leaf, way > 0)


func _blank() -> BookPages.Page:
	return BookPages.Page.new()


## Puts another page under the ink. The leaf that was there goes, or is left for
## PageTurn to turn.
func _show(page: BookPages.Page, drop := true) -> void:
	_turning.finish()
	var before := _leaf
	var at := BookPages.all.find(page)
	_leaf = BookLeaf.new(page, (at if at >= 0 else BookPages.all.size()) + 1)
	_book.add_child(_leaf)
	_book.move_child(_leaf, before.get_index() + 1)
	if drop:
		before.queue_free()
	_follow(_leaf)
	_place_leaf()
	_show_buttons()


func _follow(leaf: BookLeaf) -> void:
	leaf.sheet.home_of = _marks.home_of
	leaf.sheet.changed.connect(_on_changed)
	leaf.sheet.tried.connect(_tell.bind(false))
	leaf.sheet.finished.connect(_on_finished)
	leaf.sheet.hint.connect(func(words: String) -> void: say(_title.text, words))
	leaf.sheet.swept.connect(turn)


## A page that everything has been taken off is an empty page again.
func _forget_if_empty(page: BookPages.Page) -> void:
	if page.is_empty() and BookPages.all.has(page):
		BookPages.remove(page)


# --- The book itself --------------------------------------------------------------------

func _arrange() -> void:
	_page.x = minf(size.x / 2.0 - COVER.x, (size.y - COVER.y * 2.0) * 0.82)
	_page.y = minf(size.y - COVER.y * 2.0, _page.x * 1.42)
	_book.size = Vector2(_page.x * 2.0, _page.y)
	_book.position = (size - _book.size) / 2.0
	for part: Control in [_cover, _bends]:
		part.size = _book.size
	_marks.size = _page
	_turning.finish()
	_turning.position = Vector2(_page.x, 0)
	_turning.size = _page
	# The four buttons stand in a row over the line, with its name between them.
	_clear.position = Vector2(_page.x + 12.0, 14)
	_undo.position = _clear.position + Vector2(_clear.size.x + 6.0, 0)
	_leave.position = Vector2(_page.x * 2.0 - _leave.size.x - 12.0, 14)
	_done.position = Vector2(_leave.position.x - _done.size.x - 6.0, 9)
	_back.position = Vector2(_page.x + 6.0, _page.y - LeafArrow.LARGE.y - 4.0)
	_next.position = Vector2(_page.x * 2.0 - LeafArrow.LARGE.x - 6.0, _back.position.y)
	var beside := _undo.position.x + _undo.size.x + 8.0
	_title.position = Vector2(beside, 14)
	_title.size = Vector2(_done.position.x - 8.0 - beside, _clear.size.y)
	_place_leaf()
	for part: Control in [_cover, _bends]:
		part.queue_redraw()


## The sentence goes under the line, however many rows that has.
func _place_leaf() -> void:
	_leaf.position = Vector2(_page.x, 0)
	_leaf.size = _page
	_leaf.lay_out()
	var room := sheet.words_room()
	_body.position = _leaf.position + room.position
	_body.size = room.size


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
