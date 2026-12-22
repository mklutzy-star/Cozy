class_name SymbolsLeaf
extends BookLeaf
## The leaves the ribbon turns to. The first has the six signs that choose a spell,
## each beside its opposite. After it come the modifiers, which go with any spell.

signal chosen(card: SymbolCard)
signal taken_off(card: ModifierCard)
signal lifted(card: SymbolCard, at: Vector2)
signal dragged(at: Vector2)
signal dropped(at: Vector2)
signal turned(to: int)

## The heading of each leaf of modifiers, and which set is on it.
const LEAVES := [
	["The alchemists' symbols", "alchemy"],
	["Symbols of the old craft", "original"],
	["Symbols out of songs", "first eight"],
]
const FOOT := 58.0

## Which of these leaves it is. The first one is 0.
var number := 0
var cards: Array[SymbolCard] = []
var _element := ""
var _foot := Control.new()
var _back := LeafArrow.new(-1)
var _on := LeafArrow.new(1)


func _init(its_number := 0) -> void:
	super()
	number = its_number
	order = 1 + SpellBook.SPELLS.size() + number
	if number == 0:
		for sign_name: String in Symbols.SIGNS:
			_add(SignCard.new(sign_name))
	else:
		for id in Symbols.in_set(LEAVES[number - 1][1]):
			var card := ModifierCard.new(id)
			card.taken_off.connect(taken_off.emit)
			_add(card)
	put(_foot)
	_foot.draw.connect(_draw_foot)
	for arrow: LeafArrow in [_back, _on]:
		put(arrow)
		arrow.tapped.connect(func(way: int) -> void: turned.emit(number + way))
	_back.visible = number > 0
	_on.visible = number < LEAVES.size()


func _add(card: SymbolCard) -> void:
	card.chosen.connect(chosen.emit)
	card.lifted.connect(lifted.emit)
	card.dragged.connect(dragged.emit)
	card.dropped.connect(dropped.emit)
	cards.append(card)
	put(card)


## Shows which of them are on the page, and what the signs make of this element.
func show_for(element: String, guides: SymbolGuides) -> void:
	_element = element
	for card in cards:
		if card is SignCard:
			card.show_for(element, card.id == guides.sign_name)
		else:
			card.count = guides.count(card.id)
	_heading.queue_redraw()


func _words() -> Array[String]:
	if number > 0:
		return [LEAVES[number - 1][0], "They work with every mark. Add as many as you like."]
	return ["Symbols", "The dark ones work with %s." % SpellBook.SPELLS[_element].element if _element else "Add one to a mark to change what it does."]


func _lay_out() -> void:
	super()
	var cell := Vector2(width() / 2.0, (size.y - HEAD - FOOT) / ceilf(cards.size() / 2.0))
	for n in cards.size():
		@warning_ignore("integer_division")
		cards[n].position = Vector2(SIDE + cell.x * (n % 2), HEAD + cell.y * (n / 2))
		cards[n].size = cell
	_foot.position = Vector2(SIDE, size.y - FOOT)
	_foot.size = Vector2(width(), FOOT)
	_back.position = _foot.position
	_on.position = _foot.position + Vector2(width() - LeafArrow.WIDE, 0)


func _draw_foot() -> void:
	var left := LeafArrow.WIDE
	var between := _foot.size.x - left * 2.0
	BookPrint.line(_foot, "Tap one to add it, or drag it there." if number else "Tap one, or drag it where you want it.", Vector2(left, 14), between, 18)
	BookPrint.line(_foot, "More of the same makes it count again." if number else "More of the same makes it stronger.", Vector2(left, 36), between, 18)
