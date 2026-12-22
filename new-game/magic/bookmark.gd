class_name Bookmark
extends TouchZone
## The red ribbon over the top corner of the book of marks. One tug turns to the
## symbols, and the next turns back to the spells.

signal pulled

const SILK := preload("res://magic/book/ribbon.png")
const LONG := Vector2(64, 148)
const PIECES := 9
const CREAM := Color("fbf0d2")

## Which side of the turn it is on, for the picture and word sewn on it.
var at_symbols := false: set = _set_at_symbols

var _word := Control.new()
var _time := 0.0
var _tug := 0.0
var _swing := 0.0


func _init() -> void:
	super()
	size = LONG
	texture_filter = TEXTURE_FILTER_NEAREST
	_word.mouse_filter = MOUSE_FILTER_IGNORE
	_word.texture_filter = TEXTURE_FILTER_LINEAR
	_word.draw.connect(func() -> void: BookPrint.line(_word, "Spells" if at_symbols else "Symbols", Vector2(2, 0), LONG.x - 4.0, 18, CREAM))
	add_child(_word)


func _set_at_symbols(value: bool) -> void:
	at_symbols = value
	_word.queue_redraw()


func touch_down(_at: Vector2) -> void:
	var spring := create_tween().set_parallel()
	spring.tween_property(self, "_tug", 0.0, 0.7).from(20.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	spring.tween_property(self, "_swing", 0.0, 1.1).from(9.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	pulled.emit()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time += delta
		_word.position = _middle(0.62) - Vector2(LONG.x / 2.0, 0)
		queue_redraw()


## The middle of the ribbon, this share of the way down. It hangs a little loose.
func _middle(down: float) -> Vector2:
	return Vector2(LONG.x / 2.0 + down * down * (2.2 * sin(_time * 1.6 - down * 2.0) + _swing), down * (LONG.y + _tug))


func _draw() -> void:
	var half := Vector2(LONG.x / 2.0, 0)
	var left := 0.5 if at_symbols else 0.0
	for shadow: bool in [true, false]:
		var off := Vector2(5, 6) if shadow else Vector2.ZERO
		for n in PIECES:
			var from := float(n) / PIECES
			var to := float(n + 1) / PIECES
			var top := _middle(from) + off * from
			var bottom := _middle(to) + off * to
			# It catches the light where it turns towards it.
			var light := 1.0 + (bottom.x - top.x) * 0.09
			var color := Color(0.1, 0.05, 0.02, 0.36) if shadow else Color(light, light, light)
			draw_primitive([top - half, top + half, bottom + half, bottom - half], [color, color, color, color],
				[Vector2(left, from), Vector2(left + 0.5, from), Vector2(left + 0.5, to), Vector2(left, to)], SILK)
