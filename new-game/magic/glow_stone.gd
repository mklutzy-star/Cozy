class_name GlowStone
extends Node3D
## What makes a stone glow. Light has gone into it, and it comes out again bit by bit, as
## it did from the stones of Bologna. When it is dark, the light of a spell fills it again.

const ITEM := "glow_stone"
## Seconds until it has gone dark, and the most of them that lie about at once.
const LASTS := 300.0
const MOST := 14
const TONE := Color("ffb765")
## How much light it gives, and how far.
const ENERGY := 0.85
const REACH := 3.6
## Seconds between two looks at whether light falls on it.
const LOOKS := 0.5

static var all: Array[GlowStone] = []

var _left := LASTS
var _all_of_it := LASTS
var _since := 0.0
var _glow := Glow.new(TONE, ENERGY, REACH)
var _stone: Thing


static func make(power := 1.0) -> Thing:
	var stone := Items.make(ITEM)
	var glow := GlowStone.new()
	glow._stone = stone
	glow._left = LASTS * power
	glow._all_of_it = glow._left
	stone.look.add_child(glow)
	return stone


func _enter_tree() -> void:
	if not all.has(self):
		all.append(self)
	if all.size() > MOST:
		_lose_one.call_deferred()


func _exit_tree() -> void:
	if is_queued_for_deletion() or not is_instance_valid(_stone) or _stone.is_queued_for_deletion():
		all.erase(self)


func _ready() -> void:
	_glow.position.y = 0.06
	add_child(_glow)
	_show()


## The oldest one that nobody carries.
static func _lose_one() -> void:
	for one in all:
		if is_instance_valid(one._stone) and one._stone.is_inside_tree():
			all.erase(one)
			Matter.current.remove(one._stone)
			return


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_left = maxf(_left - delta, 0.0)
	_since += delta
	if _since > LOOKS:
		_since = 0.0
		if Shine.on(global_position) > 0.1:
			_left = _all_of_it
		_stone.note = "" if _left > 0.0 else "It has gone dark. The light of a spell would wake it."
		_show()


## It fades over the last quarter of its time.
func _show() -> void:
	var much := smoothstep(0.0, 0.25, _left / _all_of_it)
	_glow.energy = ENERGY * much
	_stone.skin.set_shader_parameter("glow", 1.5 * much)
