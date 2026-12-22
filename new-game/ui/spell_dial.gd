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
	var color: Color = PageMarks.mixed(spell.ball) if spell.ball else SpellBook.SPELLS[spell.spell].color
	if spell.lasts == INF and spell.ball:
		# It never goes out, so the ring stays whole.
		draw_circle(middle, RADIUS, Hud.NIGHT)
		draw_arc(middle, RADIUS - 3.0, 0, TAU, 32, PageCaster.GOLD, 4.0)
		_draw_elements(middle)
		return
	if spell.lasts == INF:
		_draw_kept(middle, color)
		return
	var left := spell.left()
	# It blinks for the last few seconds.
	var faint := left < 6.0 and fmod(left, 0.6) < 0.3
	draw_circle(middle, RADIUS, Hud.NIGHT)
	draw_arc(middle, RADIUS - 3.0, 0, TAU, 32, Color(Hud.CREAM, 0.18), 4.0)
	draw_arc(middle, RADIUS - 3.0, -PI / 2.0, -PI / 2.0 + TAU * left / spell.lasts, 32, Color(color, 0.4 if faint else 1.0), 4.0)
	if spell.ball:
		_draw_elements(middle)
	else:
		SpellPaper.draw_mark(self, spell.spell, middle, 11.0, color, 2.5)


## The mark of everything that is in it, as they sit in the middle of the page.
func _draw_elements(middle: Vector2) -> void:
	var kinds := Ball.ELEMENTS.filter(spell.ball.has)
	var places := PageSheet.seats(kinds.size())
	for n in kinds.size():
		var spot: Vector2 = middle + places.spots[n] * 30.0
		for stroke in PageMarks.strokes(kinds[n]):
			draw_polyline(Transform2D(0.0, Vector2.ONE * places.half * (42.0 if kinds.size() == 1 else 31.0), 0.0, spot) * stroke, PageMarks.color(kinds[n], "pale"), 2.0 if kinds.size() < 4 else 1.4)


## It has no time to show, only the paper it hangs on.
func _draw_kept(middle: Vector2, color: Color) -> void:
	draw_circle(middle, RADIUS, Hud.NIGHT)
	draw_rect(Rect2(middle - Vector2(14, 17), Vector2(28, 34)), Color("e6dcc0"))
	draw_rect(Rect2(middle - Vector2(14, 17), Vector2(28, 34)), color, false, 2.0)
	SpellPaper.draw_mark(self, spell.spell, middle - Vector2(0, 5), 8.0, Hud.INK, 2.0)
	BookPrint.strokes(self, Symbols.strokes("keep"), middle + Vector2(0, 10), 5.0, BookPrint.RED, 1.8)
