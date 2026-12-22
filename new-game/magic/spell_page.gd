class_name SpellPage
extends Control
## The drawing screen: the paper on the right, the seven marks on the left.

signal closed

var paper := SpellPaper.new()
var _again := RoundButton.new("Clear", 40.0)
var _leave := RoundButton.new("Stop", 40.0)
var _cards: Array[MarkCard] = []
var _sign_cards: Array[SignCard] = []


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
	for sign_name: String in ["push", "part", "rise"]:
		var card := SignCard.new(sign_name)
		card.chosen.connect(_choose_sign)
		_sign_cards.append(card)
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


func _choose(spell: String) -> void:
	paper.guide = "" if paper.guide == spell else spell
	paper.queue_redraw()
	for card in _cards:
		card.on = card.spell == paper.guide
		card.queue_redraw()


func _choose_sign(sign_name: String) -> void:
	paper.guide_sign = "" if paper.guide_sign == sign_name else sign_name
	paper.queue_redraw()
	for card in _sign_cards:
		card.on = card.sign_name == paper.guide_sign
		card.queue_redraw()


func _arrange() -> void:
	var side := minf(size.y - 60.0, size.x * 0.5 - 20.0)
	paper.size = Vector2.ONE * side
	paper.position = Vector2(size.x - side - 26.0, (size.y - side) / 2.0)
	paper.queue_redraw()
	var room := paper.position.x - 32.0
	var step := minf(room / 7.0, 88.0)
	for n in 7:
		_cards[n].position = Vector2(16.0 + step * n, size.y - 122.0)
	for n in _sign_cards.size():
		_sign_cards[n].position = Vector2(16.0 + (SignCard.SIZE.x + 10.0) * n, size.y - 206.0)
	_again.position = Vector2(paper.position.x - 100.0, size.y - 320.0)
	_leave.position = Vector2(paper.position.x - 100.0, size.y - 222.0)
