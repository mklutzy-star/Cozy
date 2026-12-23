class_name SpellDial
extends TouchZone
## Something a spell left that is still going: the sign of its element, inside a ring
## that runs down. Tap it to end it.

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
	var color := LineMarks.color(spell.element) if LineMarks.is_element(spell.element) else Hud.CREAM
	draw_circle(middle, RADIUS, Hud.NIGHT)
	if LineMarks.is_element(spell.element):
		LineMarks.draw(self, spell.element, middle, 11.0, 1.0, Hud.CREAM)
	if spell.lasts == INF:
		# It never goes out, so the ring stays whole.
		draw_arc(middle, RADIUS - 3.0, 0, TAU, 32, color, 4.0)
		return
	var left := spell.left()
	# It blinks for the last few seconds.
	var faint := left < 6.0 and fmod(left, 0.6) < 0.3
	draw_arc(middle, RADIUS - 3.0, 0, TAU, 32, Color(Hud.CREAM, 0.18), 4.0)
	draw_arc(middle, RADIUS - 3.0, -PI / 2.0, -PI / 2.0 + TAU * left / spell.lasts, 32, Color(color, 0.4 if faint else 1.0), 4.0)
