class_name Bolt
extends Node3D
## Fire or water thrown in a straight line. Whatever it strikes decides what
## happens next.

const SPEED := 17.0
const RANGE := 30.0

var spell := "fire"
var way := Vector3.FORWARD
## How many Push signs sent it.
var power := 1

var _gone := 0.0
var _since_puff := 0.0
var _body := MeshInstance3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	if spell == "fire":
		var flame := Flame.new()
		flame.tall = 0.26 + 0.06 * power
		flame.position.y = -0.1
		add_child(flame)
	var ball := SphereMesh.new()
	ball.radius = 0.07 + 0.02 * power
	ball.height = ball.radius * 2.0
	ball.radial_segments = 7
	ball.rings = 4
	_body.mesh = ball
	_body.material_override = Shapes.flat(SpellBook.SPELLS[spell].pale)
	add_child(_body)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	var from := global_position
	var to := from + way * SPEED * delta
	var hit := Matter.current.ray(from, to, Matter.GROUND | Matter.SMALL | Matter.BIG | Matter.BARRIER)
	if hit:
		_strike(hit)
		queue_free()
		return
	global_position = to
	_gone += SPEED * delta
	_since_puff += delta
	if _since_puff > 0.05:
		_since_puff = 0.0
		get_parent().add_child(Shapes.burst(from, SpellBook.SPELLS[spell].color, 3, 0.035, 0.15, 0.4, 1.0, 1.0))
	if _gone > RANGE or to.y < 0.0:
		Matter.current.puff(to, Color("e8eef2"))
		queue_free()


func _strike(hit: Dictionary) -> void:
	var matter := Matter.current
	var words: Dictionary = SpellBook.SPELLS[spell]
	get_parent().add_child(Shapes.burst(hit.position + hit.normal * 0.05, words.pale, 14, 0.05, 1.3, 0.7, 1.4, 2.0))
	if (hit.collider as CollisionObject3D).collision_layer & Matter.BARRIER:
		return
	if spell == "water":
		matter.douse_near(hit.position, 0.6 + 0.2 * power)
		for n in 30:
			var out := Vector3(randf_range(-1, 1), randf_range(0.2, 1.6), randf_range(-1, 1))
			matter.water.add_drop(hit.position + hit.normal * 0.08, out + hit.normal * 0.6, 0.08 * power)
	elif hit.collider is Thing:
		matter.heat(hit.collider)
	else:
		matter.heat_spot(hit.position, hit.normal, matter.stuff_of(hit.collider, hit.position))
