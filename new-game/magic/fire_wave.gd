class_name FireWave
extends Node3D
## A wave of flame that rolls on over the ground and lights what it meets. It stops at walls
## and runs over water without burning there. The squares are played by whoever makes it.

## It looks at what it meets this often, and leaves a fire this often, in metres.
const LIGHTS_EVERY := 0.5
const BURNS_EVERY := 1.7
## How far to either side of its line it lights things.
const WIDE := 0.9

var way := Vector3.BACK
## Metres a second, and metres that it goes.
var speed := 9.0
var far := 8.0
## Seconds that what it leaves burns.
var stays := 2.0
var wide := WIDE
var hard := 0

var _gone := 0.0
var _lit := 0.0
var _burnt := 0.0
var _met: Array[Thing] = []


func _ready() -> void:
	var glow := Glow.new(Flame.LIGHT, 2.2, 6.0)
	glow.flickers = true
	glow.position.y = 0.8
	add_child(glow)
	_light()
	_burn()


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	var step := speed * delta
	var chest := global_position + Vector3.UP * 0.4
	var wall := Matter.current.ray(chest, chest + way * (step + 0.3), Matter.GROUND)
	if _gone >= far or wall and wall.normal.y < 0.5:
		_light()
		queue_free()
		return
	_gone += step
	global_position += way * step
	var from := global_position + Vector3.UP * 1.2
	var under := Matter.current.ray(from, from + Vector3.DOWN * 3.0, Matter.GROUND)
	if under:
		global_position.y = maxf(under.position.y, Matter.current.water_top(global_position))
	if _gone - _lit > LIGHTS_EVERY:
		_lit = _gone
		_light()
	if _gone - _burnt > BURNS_EVERY:
		_burnt = _gone
		_burn()


## Whatever is in it feels the heat, once.
func _light() -> void:
	var matter := Matter.current
	matter.heated.emit(global_position + Vector3.UP * 0.2)
	matter.warm(global_position, wide + 0.6, 0.8)
	matter.water.melt(global_position, wide + 0.3)
	for thing: Thing in matter.things.duplicate():
		if thing.is_inside_tree() and not _met.has(thing) and thing.middle().distance_to(global_position) < wide + thing.half_size() * 0.5 + 0.2:
			_met.append(thing)
			for n in 1 + hard:
				if not thing.lit and thing.burning < 0.0 and not thing.is_queued_for_deletion():
					matter.heat(thing)
	for wick in Furnishings.wicks(global_position, wide):
		matter.heated.emit(wick)


func _burn() -> void:
	var matter := Matter.current
	var under := matter.ray(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 0.6, Matter.GROUND | Matter.BIG)
	if under and matter.water.depth_at(under.position) < Water.SEEN and matter.water_top(under.position) < under.position.y:
		matter.heat_spot(under.position, under.normal, matter.stuff_of(under.collider, under.position), 0.9 + 0.3 * hard, "", stays)
