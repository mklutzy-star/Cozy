class_name GreatLeaves
extends Node3D
## Leaves that lie on open water, big enough to carry somebody. They sink under the feet a
## little, and rot away when their time is up.

const WIDE := 0.95
## How far a leaf goes down under somebody, in metres.
const SINKS := 0.05

var many := 3
var reach := 1.2
var player: Player
var spell: LastingSpell

var _skin := Growth.skin()
var _leaves: Array[StaticBody3D] = []
var _now := 0.0
var _wither := 0.0
var _going := false
var _level := 0.0


func _ready() -> void:
	_level = Matter.current.water_top(global_position)
	var places: Array[Transform3D] = []
	var customs: Array[Color] = []
	for n in many:
		var out := Vector2.from_angle(n * TAU / many + global_position.x) * reach
		var at := Vector3(global_position.x + out.x, _level + 0.02, global_position.z + out.y)
		var turn := Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, -PI / 2.0)
		places.append(Transform3D(turn.scaled_local(Vector3.ONE * WIDE * 2.0), at + turn * Vector3(0, -WIDE, 0)))
		customs.append(Color(Growth.PAD, n * 0.15, 1.0, randf()))
		var body := StaticBody3D.new()
		body.collision_layer = Matter.GROUND
		body.collision_mask = 0
		body.position = at - Vector3.UP * 0.04
		body.top_level = true
		body.set_meta("tags", Reactions.tags("great leaves"))
		body.set_meta("burns_by_itself", true)
		# They rot away, so nobody is put back on them after they have fallen in.
		body.set_meta("passing", true)
		var shape := CollisionShape3D.new()
		var disc := CylinderShape3D.new()
		disc.radius = WIDE * 0.9
		disc.height = 0.08
		shape.shape = disc
		body.add_child(shape)
		add_child(body)
		_leaves.append(body)
	var cards := Growth.cards(places, customs, _skin, false)
	cards.top_level = true
	add_child(cards)
	if spell:
		spell.join(self)
		spell.ended.connect(finish)


func finish() -> void:
	if _going:
		return
	_going = true
	var rots := create_tween()
	rots.tween_property(self, "_wither", 1.0, 3.0)
	rots.tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_now += delta
	_skin.set_shader_parameter("now", _now)
	_skin.set_shader_parameter("size", 1.0 - 0.6 * _wither)
	_skin.set_shader_parameter("wither", _wither)
	if player == null:
		return
	# Whoever stands on one presses it down a little.
	for leaf in _leaves:
		var off := player.global_position - leaf.global_position
		var on := Vector2(off.x, off.z).length() < WIDE and off.y < 0.4 and off.y > -0.2
		leaf.position.y = move_toward(leaf.position.y, _level + 0.02 - 0.04 - (SINKS if on else 0.0), delta * 0.15)
