class_name SpellCard
extends TouchZone
## One spell, shown as the whole drawing it takes: the mark, any signs and the
## ring. Tapping it puts the drawing on the paper, faintly, to copy.

signal chosen(card: SpellCard)

const SIZE := Vector2(142, 176)
const PAPER := Color("d9cfb8")
const PAPER_ON := Color("f1e9d3")
const SIGN := Color("8a3a2a")
## The ring's radius on the card.
const RING := 58.0

var spell := ""
var sign_name := ""
var on := false


func _init(element := "fire", its_sign := "") -> void:
	super()
	spell = element
	sign_name = its_sign
	size = SIZE


func touch_down(_at: Vector2) -> void:
	chosen.emit(self)


func _draw() -> void:
	var words := SpellBook.words(spell, sign_name)
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER_ON if on else Color(PAPER, 0.92)
	box.set_corner_radius_all(6)
	box.set_border_width_all(5 if on else 0)
	box.border_color = words.color
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var middle := Vector2(size.x / 2.0, 72.0)
	draw_arc(middle, RING, 0, TAU, 40, Hud.INK, 3.5, true)
	SpellPaper.draw_mark(self, spell, middle, RING * 0.6, Hud.INK, 4.0)
	if sign_name:
		for stroke in SignReader.model(sign_name, spell):
			var line := PackedVector2Array()
			for point in stroke:
				line.append(middle + point * RING)
			draw_polyline(line, SIGN, 5.0, true)
	Hud.label(self, words.name, Vector2(0, 154), size.x, 18, Hud.INK)
