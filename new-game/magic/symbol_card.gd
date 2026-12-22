class_name SymbolCard
extends TouchZone
## One of the symbols that change a spell, with where it goes. Tapping it puts it
## on the page to trace. It can also be dragged to a place of the player's choice.

signal chosen(card: SymbolCard)
signal lifted(card: SymbolCard, at: Vector2)
signal dragged(at: Vector2)
signal dropped(at: Vector2)

const RING := 48.0
## How far down the symbol and the drawing are.
const HIGH := 58.0
## A finger that moves this far is dragging.
const DRAG := 16.0

var sign_name := ""
## The element it would be added to, if one is chosen.
var element := ""
var on := false

var _from := Vector2.ZERO
var _pressed := false
var _dragging := false
var _wash := BookPrint.wash(RING * 1.2)


func _init(its_sign := "push") -> void:
	super()
	sign_name = its_sign
	add_child(_wash)
	show_for("", false)


## Shows what it makes of this element, or which elements it works on.
func show_for(its_element: String, chosen_now: bool) -> void:
	element = its_element
	on = chosen_now
	_wash.visible = works()
	if element:
		_wash.self_modulate = Color(SpellBook.SPELLS[element].wash, 0.95 if on else 0.3)
	queue_redraw()


func works() -> bool:
	return element != "" and SpellBook.SIGNED.has(element + "+" + sign_name)


func touch_down(at: Vector2) -> void:
	_from = at
	_pressed = true
	_dragging = false
	queue_redraw()


func touch_move(at: Vector2) -> void:
	if not _dragging and at.distance_to(_from) > DRAG:
		_dragging = true
		lifted.emit(self, at)
	if _dragging:
		dragged.emit(at)


func touch_up(at: Vector2) -> void:
	_pressed = false
	queue_redraw()
	if _dragging:
		dropped.emit(at)
	else:
		chosen.emit(self)


func _draw() -> void:
	var plate := Vector2(size.x * 0.68, HIGH)
	_wash.position = plate - _wash.size / 2.0
	# The ones of no use here are printed pale.
	var pale := 0.0 if works() or element == "" else 0.62
	var black := BookPrint.BLACK.lerp(BookPrint.PAPER, pale)
	var red := BookPrint.RED.lerp(BookPrint.PAPER, pale)
	BookPrint.symbol(self, Vector2(size.x * 0.24, HIGH), sign_name, red, 1.25 if _pressed else 1.0)
	draw_arc(plate, RING, 0, TAU, 44, black, 2.7, true)
	if not works():
		BookPrint.line(self, "mark", plate - Vector2(RING, 0), RING * 2.0, 18, black.lerp(BookPrint.PAPER, 0.45), BookPrint.HAND)
	BookPrint.plate(self, plate, RING, element if works() else "", sign_name, false, red)
	var title: String = SignReader.NAMES[sign_name]
	BookPrint.line(self, title, Vector2(0, 126), size.x, 27, black)
	if on:
		var half := BookPrint.TYPE.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x / 2.0
		BookPrint.line(self, "☞", Vector2(size.x / 2.0 - half - 44.0, 126), 40, 32, BookPrint.RED)
	BookPrint.line(self, SignReader.MEANS[sign_name], Vector2(0, 152), size.x, 19, black)
	if element == "":
		_draw_elements(177.0)
	else:
		var makes: String = SpellBook.words(element, sign_name).name if works() else "Not with %s yet" % SpellBook.SPELLS[element].element
		BookPrint.line(self, makes, Vector2(0, 176), size.x, 20, red, BookPrint.HAND)


## The small marks of the elements it works on.
func _draw_elements(high: float) -> void:
	var those := SpellBook.elements_for(sign_name)
	for n in those.size():
		var at := Vector2(size.x / 2.0 + (n - (those.size() - 1) / 2.0) * 36.0, high)
		SpellPaper.draw_mark(self, those[n], at, 12.0, BookPrint.RED, 2.2)
