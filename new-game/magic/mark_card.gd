class_name MarkCard
extends TouchZone
## One element's tab down the edge of the book of marks. Tapping it turns to the
## element's spells.

signal chosen(spell: String)

## How far a tab is pulled out when its leaf is open.
const OUT := 9.0

var spell := ""
var on := false: set = _set_on

var _wash := BookPrint.wash(33.0)
var _out := 0.0


func _init(id := "fire") -> void:
	super()
	spell = id
	_wash.self_modulate = Color(SpellBook.SPELLS[spell].wash, 0.55)
	add_child(_wash)


func _set_on(value: bool) -> void:
	if on != value:
		on = value
		_slide(OUT if on else 0.0)


## Two small tugs, to show that this is one of those to tap next.
func beckon() -> void:
	var tug := create_tween().set_trans(Tween.TRANS_SINE)
	for n in 2:
		tug.tween_method(_move, 0.0, OUT, 0.12)
		tug.tween_method(_move, OUT, 0.0, 0.16)


func touch_down(_at: Vector2) -> void:
	chosen.emit(spell)


func _slide(goal: float) -> void:
	if is_inside_tree():
		create_tween().tween_method(_move, _out, goal, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	else:
		_move(goal)


func _move(out: float) -> void:
	_out = out
	queue_redraw()


func _draw() -> void:
	var tab := Rect2(-_out, 2, size.x + _out, size.y - 4)
	var paper := Color("f3e9cb") if on else Color("d9c594")
	draw_rect(Rect2(tab.position + Vector2(-2, 3), tab.size), Color(0.16, 0.08, 0.04, 0.35))
	draw_rect(tab, paper)
	draw_rect(Rect2(tab.position, Vector2(3, tab.size.y)), paper.darkened(0.18))
	draw_rect(Rect2(tab.position + Vector2(0, tab.size.y - 2), Vector2(tab.size.x, 2)), paper.darkened(0.25))
	var middle := Vector2(size.x / 2.0 - _out, size.y * 0.42)
	_wash.position = middle - _wash.size / 2.0
	SpellPaper.draw_mark(self, spell, middle, 23.0, BookPrint.BLACK, 3.6)
	BookPrint.line(self, SpellBook.SPELLS[spell].element, Vector2(-_out, size.y - 15.0), size.x, 18)
