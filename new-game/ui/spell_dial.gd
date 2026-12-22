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
	draw_circle(middle, RADIUS, Hud.NIGHT)
	_draw_elements(middle)
	if spell.lasts == INF:
		# It never goes out, so the ring stays whole.
		draw_arc(middle, RADIUS - 3.0, 0, TAU, 32, PageCaster.GOLD, 4.0)
		return
	var left := spell.left()
	# It blinks for the last few seconds.
	var faint := left < 6.0 and fmod(left, 0.6) < 0.3
	draw_arc(middle, RADIUS - 3.0, 0, TAU, 32, Color(Hud.CREAM, 0.18), 4.0)
	draw_arc(middle, RADIUS - 3.0, -PI / 2.0, -PI / 2.0 + TAU * left / spell.lasts, 32, Color(PageMarks.mixed(spell.ball), 0.4 if faint else 1.0), 4.0)


## The mark of everything that is in it, as they sit in the middle of the page.
func _draw_elements(middle: Vector2) -> void:
	var kinds := Ball.ELEMENTS.filter(spell.ball.has)
	var places := PageSheet.seats(kinds.size())
	for n in kinds.size():
		var spot: Vector2 = middle + places.spots[n] * 30.0
		for stroke in PageMarks.strokes(kinds[n]):
			draw_polyline(Transform2D(0.0, Vector2.ONE * places.half * (42.0 if kinds.size() == 1 else 31.0), 0.0, spot) * stroke, PageMarks.color(kinds[n], "pale"), 2.0 if kinds.size() < 4 else 1.4)
