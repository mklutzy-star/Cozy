class_name SpellDial
extends TouchZone
## A spell that is still going: its mark, inside a ring that runs down. Tap it
## to end the spell.

const RADIUS := 25.0

var spell: LastingSpell


func _init(of: LastingSpell = null) -> void:
	super()
	spell = of
	size = Vector2.ONE * RADIUS * 2.0


func touch_down(_at: Vector2) -> void:
	if is_instance_valid(spell):
		spell.stop()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(spell):
		return
	var middle := size / 2.0
	var color: Color = SpellBook.SPELLS[spell.spell].color
	var left := spell.left()
	# It blinks for the last few seconds.
	var faint := left < 6.0 and fmod(left, 0.6) < 0.3
	draw_circle(middle, RADIUS, Hud.NIGHT)
	draw_arc(middle, RADIUS - 3.0, 0, TAU, 32, Color(Hud.CREAM, 0.18), 4.0)
	draw_arc(middle, RADIUS - 3.0, -PI / 2.0, -PI / 2.0 + TAU * left / spell.lasts, 32, Color(color, 0.4 if faint else 1.0), 4.0)
	SpellPaper.draw_mark(self, spell.spell, middle, 11.0, color, 2.5)
