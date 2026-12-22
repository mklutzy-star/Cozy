class_name SymbolsLeaf
extends BookLeaf
## The leaf the ribbon turns to: the six symbols, each beside its opposite. Once
## an element is chosen, it shows what each of them makes of it.

signal chosen(card: SymbolCard)
signal lifted(card: SymbolCard, at: Vector2)
signal dragged(at: Vector2)
signal dropped(at: Vector2)

const FOOT := 58.0

var cards: Array[SymbolCard] = []
var _element := ""
var _foot := Control.new()


func _init() -> void:
	super()
	order = 1 + SpellBook.SPELLS.size()
	for sign_name: String in SignReader.NAMES:
		var card := SymbolCard.new(sign_name)
		card.chosen.connect(chosen.emit)
		card.lifted.connect(lifted.emit)
		card.dragged.connect(dragged.emit)
		card.dropped.connect(dropped.emit)
		cards.append(card)
		put(card)
	put(_foot)
	_foot.draw.connect(_draw_foot)


func show_for(element: String, symbol: String) -> void:
	_element = element
	for card in cards:
		card.show_for(element, card.sign_name == symbol)
	_heading.queue_redraw()


func _words() -> Array[String]:
	return ["Symbols", "The dark ones work with %s." % SpellBook.SPELLS[_element].element if _element else "Add one to a mark to change what it does."]


func _lay_out() -> void:
	super()
	var cell := Vector2(width() / 2.0, (size.y - HEAD - FOOT) / 3.0)
	for n in cards.size():
		@warning_ignore("integer_division")
		cards[n].position = Vector2(SIDE + cell.x * (n % 2), HEAD + cell.y * (n / 2))
		cards[n].size = cell
	_foot.position = Vector2(SIDE, size.y - FOOT)
	_foot.size = Vector2(width(), FOOT)


func _draw_foot() -> void:
	BookPrint.line(_foot, "Tap a symbol, or drag it to where you want to draw it.", Vector2(0, 12), _foot.size.x, 18)
	BookPrint.line(_foot, "Add more of the same to make the spell stronger.", Vector2(0, 34), _foot.size.x, 18)
