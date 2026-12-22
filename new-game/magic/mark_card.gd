class_name MarkCard
extends TouchZone
## One spell in the list beside the paper. Tapping it shows its mark to copy.

signal chosen(spell: String)

var spell := ""
var on := false


func _init(id := "") -> void:
	super()
	spell = id
	size = Vector2(78, 104)


func touch_down(_at: Vector2) -> void:
	chosen.emit(spell)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("e8dfc8") if on else Color("d9cfb8", 0.9))
	if on:
		draw_rect(Rect2(Vector2.ZERO, size), SpellBook.SPELLS[spell].color, false, 5.0)
	SpellPaper.draw_mark(self, spell, Vector2(39, 38), 25.0, Hud.INK, 4.0)
	Hud.label(self, SpellBook.SPELLS[spell].element, Vector2(0, 86), size.x, 17, Hud.INK)
