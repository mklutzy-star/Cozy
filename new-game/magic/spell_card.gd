class_name SpellCard
extends TouchZone
## One spell in the book of marks, shown as the whole drawing it takes: the mark,
## any symbol and the ring. Tapping it puts the drawing faintly on the page.

signal chosen(card: SpellCard)

var spell := ""
var sign_name := ""
var on := false: set = _set_on

var _wash := BookPrint.wash(BookPrint.RING * 1.22)


func _init(element := "fire", its_sign := "") -> void:
	super()
	spell = element
	sign_name = its_sign
	_wash.position = BookPrint.PLATE - _wash.size / 2.0
	_wash.rotation = 0.0
	add_child(_wash)
	on = false


func _set_on(value: bool) -> void:
	on = value
	_wash.self_modulate = Color(SpellBook.SPELLS[spell].wash, 0.95 if on else 0.3)
	queue_redraw()


func touch_down(_at: Vector2) -> void:
	chosen.emit(self)


func _draw() -> void:
	var words := SpellBook.words(spell, sign_name)
	BookPrint.plate(self, BookPrint.PLATE, BookPrint.RING, spell, sign_name)
	BookPrint.row(self, words.name, "The mark and %s" % SignReader.NAMES[sign_name] if sign_name else "The mark alone", words.does)
	if on:
		# A printer's hand points at the one on the page.
		BookPrint.line(self, "☞", Vector2(size.x - 44.0, 24), 40, 34, BookPrint.RED)
