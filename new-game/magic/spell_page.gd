class_name SpellPage
extends Control
## The drawing screen: the book of marks, lying open. The right page is the sheet
## to draw on. The left page lists the spells of an element, or the symbols that
## change them, and the red ribbon turns from one to the other.

signal closed
signal hint(title: String, body: String)

const LEATHER := preload("res://magic/book/leather.png")
## Room for the cover round the two pages, across and down.
const COVER := Vector2(30, 20)
## Leather pixels are this big, like those of the pages.
const GRAIN := 5.0
const BRASS := Color("c7a357")
## The edge of the left page that holds the seven tabs.
const INDEX := 88.0
const RISES_IN := 0.3
## Letters of the words at the head of the page.
const TITLE := 32
const BODY := 21
## How dark the pages are as they bend down into the spine: [pixels away, dark].
const SPINE := [[0.0, 0.62], [7.0, 0.36], [26.0, 0.17], [64.0, 0.06], [120.0, 0.0]]

var paper := SpellPaper.new()
## The element whose tab is out, and the symbol that is on the page to trace.
var element := ""
var symbol: String:
	get: return paper.guides.sign_name
	set(value): paper.guides.choose(value)

var _book := Control.new()
var _cover := Control.new()
var _tabs: Array[MarkCard] = []
var _leaf: BookLeaf
var _turning := PageTurn.new()
var _bends := Control.new()
var _ribbon := Bookmark.new()
var _title := Label.new()
var _body := Label.new()
var _again := InkButton.new("Clear", 35.0)
var _undo := InkButton.new("Undo", 35.0)
var _leave := InkButton.new("Close", 35.0)
## Size of one page.
var _page := Vector2.ZERO
var _moving: Tween
## Which leaf of symbols the ribbon turns to: the last one that was open.
var _symbols_at := 0


func _ready() -> void:
	MarkReader.load_marks()
	SymbolReader.load_symbols()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for part: Control in [self, _book, _cover, _bends]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_book)
	_cover.texture_filter = TEXTURE_FILTER_NEAREST
	_cover.texture_repeat = TEXTURE_REPEAT_ENABLED
	_cover.draw.connect(_draw_cover)
	_book.add_child(_cover)
	for id: String in SpellBook.SPELLS:
		var tab := MarkCard.new(id)
		tab.chosen.connect(_on_tab)
		_tabs.append(tab)
		_book.add_child(tab)
	_leaf = SpellsLeaf.new()
	_book.add_child(_leaf)
	for part: Control in [_turning, _bends, paper, _title, _body, _again, _undo, _leave, _ribbon]:
		_book.add_child(part)
	_bends.draw.connect(_draw_bends)
	for text: Label in [_title, _body]:
		text.mouse_filter = MOUSE_FILTER_IGNORE
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.add_theme_color_override("font_color", BookPrint.BLACK)
		text.visible_characters_behavior = TextServer.VC_GLYPHS_LTR
	_title.add_theme_font_override("font", BookPrint.TYPE)
	_body.add_theme_font_override("font", BookPrint.HAND)
	_body.add_theme_constant_override("line_spacing", -2)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	paper.mark_read.connect(_on_mark_read)
	paper.symbol_read.connect(_on_symbol_read)
	paper.guides.changed.connect(_on_symbols_moved)
	_ribbon.pulled.connect(_on_ribbon)
	_again.pressed.connect(_on_clear)
	_undo.pressed.connect(_on_undo)
	_leave.pressed.connect(closed.emit)
	resized.connect(_arrange)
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


## The book comes up from below, with a clean page in it.
func open() -> void:
	paper.fresh()
	paper.meant = ""
	_rise((size.y - _book.size.y) / 2.0, 1.0)
	_tell()


func close() -> void:
	paper.guides.let_go()
	_rise(size.y, 0.0)
	_moving.chain().tween_callback(hide)


## The drawn page, loose, in the same place on the screen. A clean one is under it.
func tear_out() -> Control:
	var loose := TextureRect.new()
	loose.texture = BookLeaf.PAGE
	loose.texture_filter = TEXTURE_FILTER_NEAREST
	loose.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	loose.mouse_filter = MOUSE_FILTER_IGNORE
	loose.size = _page
	loose.position = _book.position + Vector2(_page.x, 0)
	var drawing := SpellPaper.new()
	drawing.copy(paper)
	drawing.size = paper.size
	drawing.position = paper.position - Vector2(_page.x, 0)
	loose.add_child(drawing)
	paper.fresh()
	return loose


## Writes what to do next at the head of the page.
func say(title: String, body: String) -> void:
	# A long title is set smaller, to stay clear of the two buttons.
	var wide := BookPrint.TYPE.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE).x
	_title.add_theme_font_size_override("font_size", mini(TITLE, int(TITLE * (_title.size.x - 24.0) / maxf(wide, 1.0))))
	_title.text = title
	var points := BODY
	while points > 13 and BookPrint.HAND.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_CENTER, _body.size.x, points).y - body.length() * points / _body.size.x > _body.size.y:
		points -= 1
	_body.add_theme_font_size_override("font_size", points)
	_body.text = body
	var writing := create_tween().set_parallel()
	writing.tween_property(_title, "visible_ratio", 1.0, 0.16).from(0.0)
	writing.tween_property(_body, "visible_ratio", 1.0, 0.3).from(0.0)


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


# --- Choosing ---------------------------------------------------------------------

## A tab turns to its element's spells, or shows the symbols what to work on. The
## mark on the sheet is read as this element, or fades if it can't be.
func _on_tab(id: String) -> void:
	var stay := _leaf is SymbolsLeaf and id != element
	if _leaf is SpellsLeaf and id != element or not id in SpellBook.elements_for(symbol):
		symbol = ""
	# Tapped again, a tab puts its spells away, unless there is a mark on the sheet.
	element = "" if _leaf is SpellsLeaf and id == element and paper.mark == "" else id
	paper.read_as(element)
	if stay:
		_mark_chosen()
	else:
		_turn_to(SpellsLeaf.new(element))
	_tell()


## The first time it clears the ink, and then the red symbols as well.
func _on_clear() -> void:
	if paper.is_clean():
		symbol = ""
		paper.guides.clear()
	paper.fresh()
	_mark_chosen()
	_tell()


func _on_undo() -> void:
	paper.undo()
	_mark_chosen()
	_tell()


func _on_ribbon() -> void:
	if _leaf is SymbolsLeaf:
		_turn_to(SpellsLeaf.new(element))
	else:
		_turn_to(SymbolsLeaf.new(_symbols_at))


## The printer's hands at the foot of the leaf.
func _on_leaf(number: int) -> void:
	_symbols_at = number
	_turn_to(SymbolsLeaf.new(number))


func _on_spell(card: SpellCard) -> void:
	_choose_sign(card.sign_name)


## A sign is put on the page to trace, or taken off it again. Every tap on a
## modifier adds another.
func _on_symbol(card: SymbolCard) -> void:
	if not _can_use(card.id):
		return
	if card is SignCard:
		_choose_sign("" if symbol == card.id else card.id)
	elif paper.guides.add(card.id):
		_mark_chosen()
		_tell(card.id)
	else:
		_say_full()


func _on_taken_off(card: ModifierCard) -> void:
	paper.take_off(card.id)
	_mark_chosen()
	_tell()


## Dragged off its leaf, a symbol goes wherever on the sheet the player puts it.
func _on_symbol_lifted(card: SymbolCard, at: Vector2) -> void:
	if _can_use(card.id):
		paper.guides.lift(card.id, paper.on_sheet(at))
		hint.emit("Choose a place for %s" % Symbols.title(card.id), "It can go anywhere on the page.\nLet go where you want to draw it.")


func _on_symbol_dragged(at: Vector2) -> void:
	paper.guides.carry(paper.on_sheet(at))


func _on_symbol_dropped(at: Vector2) -> void:
	_on_symbol_dragged(at)
	if not paper.guides.let_go():
		_say_full()


func _say_full() -> void:
	hint.emit("This page has no room left", "Slide a red symbol off it by its round grip, or tap the minus sign beside it in the book.")


func _on_symbols_moved() -> void:
	paper.forget_signs(symbol)
	_mark_chosen()
	_tell()


func _choose_sign(sign_name: String) -> void:
	symbol = sign_name
	_on_symbols_moved()


## Modifiers go with every mark. For a sign, the tabs it works on tug, unless one of
## them is already out.
func _can_use(id: String) -> bool:
	if not Symbols.SIGNS.has(id):
		if not id in Symbols.READY:
			hint.emit("The ink doesn't know %s yet" % Symbols.title(id), "%s It will come." % Symbols.facts(id).does)
		return id in Symbols.READY
	var those := SpellBook.elements_for(id)
	if element in those:
		return true
	for tab in _tabs:
		if tab.spell in those:
			tab.beckon()
	if element:
		hint.emit("%s doesn't change %s yet" % [Symbols.title(id), SpellBook.SPELLS[element].element], "It works with %s." % _list(those))
		return false
	return true


## Shows on the tabs, the left page and the sheet what is chosen.
func _mark_chosen() -> void:
	for tab in _tabs:
		tab.on = tab.spell == element
	if _leaf is SymbolsLeaf:
		_leaf.show_for(element, paper.guides)
	else:
		_leaf.show_chosen(symbol)
	paper.guide = element


func _turn_to(leaf: BookLeaf) -> void:
	var before := _leaf
	_leaf = leaf
	_book.add_child(leaf)
	_book.move_child(leaf, before.get_index() + 1)
	if leaf is SymbolsLeaf:
		leaf.chosen.connect(_on_symbol)
		leaf.lifted.connect(_on_symbol_lifted)
		leaf.dragged.connect(_on_symbol_dragged)
		leaf.dropped.connect(_on_symbol_dropped)
		leaf.taken_off.connect(_on_taken_off)
		leaf.turned.connect(_on_leaf)
	else:
		leaf.chosen.connect(_on_spell)
	leaf.position = before.position
	leaf.size = before.size
	_ribbon.at_symbols = leaf is SymbolsLeaf
	_mark_chosen()
	_turning.turn(before, leaf)


# --- What to do next -----------------------------------------------------------------

## `about` is a modifier that was just added or drawn.
func _tell(about := "") -> void:
	var modifiers := paper.guides.modifiers()
	var title := Symbols.title(about) if about else ""
	if element:
		var words := SpellBook.words(element, symbol)
		var all := Manner.sentence(element, symbol, modifiers)
		hint.emit(title if title else _strong(words.name, paper.guides.count(symbol)), "%s %s" % [all if all else words.does, _next_steps()])
	elif about:
		hint.emit(title, " ".join([Symbols.facts(about).does, Symbols.facts(about).get("example", ""), "Now choose a mark."]))
	elif symbol:
		hint.emit(Symbols.title(symbol), "%s. Tap %s to use it." % [Symbols.facts(symbol).does, _list(SpellBook.elements_for(symbol), "or")])
	elif not modifiers.is_empty():
		hint.emit("Now choose a mark", "The symbols on your page work with any of the seven.")
	else:
		hint.emit("Draw a mark, then a ring round it", "Tap a mark on the left edge to see its spells,\nor the red ribbon to see the symbols.")


func _next_steps() -> String:
	var steps: Array[String] = []
	if paper.mark != element:
		steps.append("the line across it" if MarkReader.GROWS.get(paper.mark) == element else "the mark")
	var left := paper.guides.left()
	if left > 0:
		steps.append("the red symbol" if left == 1 else "the %d red symbols" % left)
	steps.append("the ring")
	return "Draw %s." % ", then ".join(steps)


func _strong(title: String, count: int) -> String:
	return title if count < 2 else "%s, %d symbols strong" % [title, count]


## Names of elements: "Fire, Water and Wind".
func _list(elements: Array[String], last := "and") -> String:
	var names: Array = elements.map(func(id: String) -> String: return SpellBook.SPELLS[id].element)
	return names[0] if names.size() == 1 else "%s %s %s" % [", ".join(names.slice(0, -1)), last, names[-1]]


## The book turns to the mark that was drawn by itself.
func _on_mark_read(spell: String) -> void:
	if element != spell and MarkReader.GROWS.get(spell) == paper.meant:
		# With a line across it, this would be the mark whose tab is out.
		hint.emit("%s so far" % SpellBook.SPELLS[spell].element, "Draw the line across it to make it %s, or draw the ring." % SpellBook.SPELLS[element].element)
		return
	if paper.meant != spell:
		paper.meant = ""
	if element != spell:
		element = spell
		if not spell in SpellBook.elements_for(symbol):
			symbol = ""
		if _leaf is SymbolsLeaf:
			_mark_chosen()
		else:
			_turn_to(SpellsLeaf.new(element))
	if symbol or paper.guides.modifiers():
		_tell()
		return
	var words := SpellBook.words(spell)
	hint.emit("%s: %s" % [words.element, words.name], "%s Add a symbol to change it, or draw the ring." % words.does)


func _on_symbol_read(drawn: DrawnSymbol) -> void:
	var id := drawn.id
	drawn.works = paper.mark in SpellBook.elements_for(id) if Symbols.SIGNS.has(id) else _can_use(id)
	if not drawn.works and Symbols.SIGNS.has(id):
		hint.emit("%s doesn't change %s yet" % [Symbols.title(id), SpellBook.SPELLS[paper.mark].element], "The ink turns pale. Go on if there is more to draw, or tap Undo.")
	elif drawn.works:
		if Symbols.SIGNS.has(id):
			paper.forget_signs(id)
		paper.guides.follow(drawn)
		_tell("" if Symbols.SIGNS.has(id) else id)
	_mark_chosen()


# --- The book itself --------------------------------------------------------------------

func _arrange() -> void:
	_page.x = minf(size.x / 2.0 - COVER.x, (size.y - COVER.y * 2.0) * 0.82)
	_page.y = minf(size.y - COVER.y * 2.0, _page.x * 1.42)
	_book.size = Vector2(_page.x * 2.0, _page.y)
	_book.position = (size - _book.size) / 2.0
	_cover.size = _book.size
	_bends.size = _book.size
	_leaf.position = Vector2(INDEX, 0)
	_leaf.size = Vector2(_page.x - INDEX, _page.y)
	_turning.finish()
	_turning.position = _leaf.position
	_turning.size = _leaf.size
	_ribbon.position = Vector2(12, -17)
	var top := _ribbon.position.y + Bookmark.LONG.y + 7.0
	var step := (_page.y - top - 6.0) / _tabs.size()
	for n in _tabs.size():
		_tabs[n].position = Vector2(8, top + step * n)
		_tabs[n].size = Vector2(INDEX - 8.0, step - 4.0)
	# The ring goes under the words, as large as the page allows.
	var side := minf(_page.x * 1.05, _page.y - 120.0)
	paper.size = Vector2.ONE * side
	paper.position = Vector2(_page.x * 1.5 - side / 2.0, _page.y - side - (_page.y - 112.0 - side) / 2.0)
	# The buttons are up here because a hand that draws rests lower down.
	_again.position = Vector2(_page.x + 14.0, 14)
	_undo.position = _again.position + Vector2(0, _again.size.y + 6.0)
	_leave.position = Vector2(_page.x * 2.0 - _leave.size.x - 14.0, 14)
	var between := _leave.position.x - _again.position.x - _again.size.x - 12.0
	_title.position = Vector2(_page.x * 1.5 - between / 2.0, 12)
	_title.size = Vector2(between, 40)
	_body.position = Vector2(_title.position.x, 53)
	_body.size = Vector2(between, 78)
	# Symbols can go anywhere on the page but under the words and the buttons.
	paper.guides.page = Rect2(Vector2(_page.x, 0) - paper.position, _page)
	var words := _body.position.y + _body.size.y
	var in_the_way: Array[Rect2] = []
	for button: Control in [_again, _undo, _leave]:
		in_the_way.append(Rect2(button.position - paper.position, button.size).grow(4.0))
	paper.guides.set_room(Rect2(Vector2(_page.x, words) - paper.position, Vector2(_page.x, _page.y - words)), in_the_way)
	for part: Control in [_cover, _bends, paper]:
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
	BookLeaf.print_paper(_cover, Rect2(Vector2.ZERO, _page), Color(0.86, 0.83, 0.78))
	_cover.draw_texture_rect_region(BookLeaf.PAGE, Rect2(Vector2(_page.x, 0), _page), Rect2(0, 0, 102, 128))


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
