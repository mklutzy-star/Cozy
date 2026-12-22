class_name SpellsLeaf
extends BookLeaf
## The leaf with the spells of one element. Before one is chosen, it tells how
## to draw a spell instead.

signal chosen(card: SpellCard)

## The three steps: [title, when, words, mark, symbol, ring].
const HOW := [
	["Draw a mark", "First", "It goes in the middle, and says what the spell is made of.", "fire", "", false],
	["Add a symbol", "If you like", "It goes beside the mark, and says what the spell does. The red ribbon turns to them.", "fire", "push", false],
	["Close the ring", "Last", "Go right round the edge. Then the page is yours to cast, or to keep for later.", "fire", "push", true],
]
const TALLEST := 172.0

var element := ""
var cards: Array[SpellCard] = []
var _steps: Array[Control] = []


func _init(its_element := "") -> void:
	super()
	element = its_element
	if element == "":
		for how: Array in HOW:
			var step := Control.new()
			step.draw.connect(func() -> void:
				BookPrint.plate(step, BookPrint.PLATE, BookPrint.RING, how[3], how[4], how[5])
				BookPrint.row(step, how[0], how[1], how[2]))
			_steps.append(step)
			put(step)
		return
	order = 1 + SpellBook.SPELLS.keys().find(element)
	for sign_name in SpellBook.signs_for(element):
		var card := SpellCard.new(element, sign_name)
		card.chosen.connect(chosen.emit)
		cards.append(card)
		put(card)


## Marks the spell that is on the page to trace.
func show_chosen(symbol: String) -> void:
	for card in cards:
		card.on = card.sign_name == symbol


func _words() -> Array[String]:
	if element == "":
		return ["How to draw a spell", "Tap a mark on the edge to see its spells."]
	return [SpellBook.SPELLS[element].element, "Tap a spell to trace it on your page."]


func _lay_out() -> void:
	super()
	var rows := _steps.duplicate()
	rows.append_array(cards)
	var step := minf((size.y - HEAD - 8.0) / rows.size(), TALLEST)
	for n in rows.size():
		rows[n].position = Vector2(SIDE, HEAD + step * n)
		rows[n].size = Vector2(width(), step - 4.0)
