class_name SpellPage
extends Control
## The drawing screen: the paper on the right and the seven elements on the left.
## Tapping an element lays out its spells, and tapping one shows how to draw it.

signal closed
signal hint(title: String, body: String)

const STEP := 150.0

var paper := SpellPaper.new()
var _again := RoundButton.new("Clear", 40.0)
var _leave := RoundButton.new("Stop", 40.0)
var _cards: Array[MarkCard] = []
var _spell_cards: Array[SpellCard] = []


func _ready() -> void:
	MarkReader.load_marks()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(paper)
	for id: String in SpellBook.SPELLS:
		var card := MarkCard.new(id)
		card.chosen.connect(_choose)
		_cards.append(card)
		add_child(card)
	for button: RoundButton in [_again, _leave]:
		add_child(button)
	_again.pressed.connect(paper.fresh)
	_leave.pressed.connect(closed.emit)
	resized.connect(_arrange)
	_arrange()


func open() -> void:
	paper.fresh()
	visible = true
	paper.modulate.a = 1.0


## Lays out the spells of an element, or puts them away if they were out.
func _choose(element: String) -> void:
	for card in _spell_cards:
		card.queue_free()
	_spell_cards.clear()
	paper.guide = "" if paper.guide == element else element
	paper.guide_sign = ""
	for card in _cards:
		card.on = card.spell == paper.guide
		card.queue_redraw()
	if paper.guide:
		for sign_name in SpellBook.signs_for(element):
			var card := SpellCard.new(element, sign_name)
			card.chosen.connect(_choose_spell)
			_spell_cards.append(card)
			add_child(card)
		_arrange()
		_choose_spell(_spell_cards[0])
	paper.queue_redraw()


func _choose_spell(chosen: SpellCard) -> void:
	paper.guide_sign = chosen.sign_name
	paper.queue_redraw()
	for card in _spell_cards:
		card.on = card == chosen
		card.queue_redraw()
	var words := SpellBook.words(chosen.spell, chosen.sign_name)
	hint.emit(words.name, words.does + (" Draw the mark, then the red signs, then the ring." if chosen.sign_name else " Draw the mark, then the ring."))


func _arrange() -> void:
	var side := minf(size.y - 60.0, size.x * 0.5 - 20.0)
	paper.size = Vector2.ONE * side
	paper.position = Vector2(size.x - side - 26.0, (size.y - side) / 2.0)
	paper.queue_redraw()
	var room := paper.position.x - 32.0
	var step := minf(room / 7.0, 88.0)
	for n in 7:
		_cards[n].position = Vector2(16.0 + step * n, size.y - 122.0)
	for n in _spell_cards.size():
		_spell_cards[n].position = Vector2(16.0 + STEP * n, size.y - 136.0 - SpellCard.SIZE.y)
	_again.position = Vector2(paper.position.x - 100.0, size.y * 0.5 - 200.0)
	_leave.position = Vector2(paper.position.x - 100.0, size.y * 0.5 - 104.0)
