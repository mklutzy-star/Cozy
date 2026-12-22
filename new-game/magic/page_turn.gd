class_name PageTurn
extends Control
## Turns a leaf of the book of marks. The paper lifts along a fold, which runs
## from the page's edge to the spine, or back again to reach a later page.

const TAKES := 0.36
const SKIN := preload("res://magic/book/page_turn.gdshader")
## How the lifted paper is lit, from the fold to its free edge: [share, light].
const LIGHT := [[0.0, 0.55], [0.16, 0.84], [0.42, 1.0], [0.78, 0.9], [1.0, 0.74]]
const SHADOW := Color(0.14, 0.07, 0.03)

var _before: BookLeaf
var _after: BookLeaf
## What is left of the fold shows one leaf, and what is right of it the other.
var _left := ShaderMaterial.new()
var _right := ShaderMaterial.new()
var _top := 0.0
var _bottom := 0.0
var _going: Tween


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	visible = false
	for skin: ShaderMaterial in [_left, _right]:
		skin.shader = SKIN
	_right.set_shader_parameter("side", -1.0)


func turn(before: BookLeaf, after: BookLeaf) -> void:
	finish()
	_before = before
	_after = after
	var later := after.order > before.order
	before.material = _left if later else _right
	after.material = _right if later else _left
	_move(1.0 if later else 0.0)
	visible = true
	_going = create_tween()
	_going.tween_method(_move, 1.0 if later else 0.0, 0.0 if later else 1.0, TAKES)
	_going.tween_callback(finish)


func finish() -> void:
	if _before == null:
		return
	_going.kill()
	_before.queue_free()
	_before = null
	_after.material = null
	visible = false


func _move(amount: float) -> void:
	# The top corner goes first, as if it were pulled by the ribbon.
	_top = size.x * smoothstep(0.0, 0.8, amount)
	_bottom = size.x * smoothstep(0.2, 1.0, amount)
	for skin: ShaderMaterial in [_left, _right]:
		skin.set_shader_parameter("top", global_position + Vector2(_top, 0))
		skin.set_shader_parameter("bottom", global_position + Vector2(_bottom, size.y))
	queue_redraw()


func _draw() -> void:
	var up := sin(PI * (_top + _bottom) / size.x / 2.0)
	if up < 0.02:
		return
	_shade(_at(0.0, false), _at(0.0, true), -34.0 * up, 0.4 * up)
	_shade(_at(1.0, false), _at(1.0, true), 58.0 * up, 0.42 * up)
	for n in LIGHT.size() - 1:
		var from: Array = LIGHT[n]
		var to: Array = LIGHT[n + 1]
		_paper(from[0], to[0], from[1], to[1])


## A point on the lifted paper: 0 is the fold and 1 the free edge.
func _at(share: float, bottom: bool) -> Vector2:
	var fold := _bottom if bottom else _top
	var bulge := 14.0 * sin(PI * fold / size.x) * sin(PI * minf(share + 0.3, 1.0))
	return Vector2(fold + share * size.x * 0.27 * sin(PI * fold / size.x), size.y + bulge if bottom else -bulge)


func _paper(from: float, to: float, light: float, next: float) -> void:
	var near := Color(light, light, light)
	var far := Color(next, next, next)
	draw_primitive([_at(from, false), _at(to, false), _at(to, true), _at(from, true)], [near, far, far, near],
		[Vector2(from * 0.4, 0), Vector2(to * 0.4, 0), Vector2(to * 0.4, 1), Vector2(from * 0.4, 1)], BookLeaf.PAGE)


## A shadow that fades sideways from a line down the page.
func _shade(top: Vector2, bottom: Vector2, across: float, dark: float) -> void:
	var over := Vector2(across, 0)
	var near := Color(SHADOW, dark)
	var far := Color(SHADOW, 0.0)
	draw_primitive([top, top + over, bottom + over, bottom], [near, far, far, near], [])
