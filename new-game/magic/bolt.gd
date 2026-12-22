class_name Bolt
extends Node3D
## Fire or water thrown in a straight line. Whatever it strikes decides what
## happens next.

const SPEED := 17.0
const RANGE := 30.0
## How often it can fly back from a barrier.
const BOUNCES := 4

var spell := "fire"
var way := Vector3.FORWARD
## How many Push signs sent it.
var power := 1

var _gone := 0.0
var _bounced := 0
var _since_puff := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var wide := 0.09 + 0.025 * power
	var body := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = wide
	ball.height = wide * 2.0
	ball.radial_segments = 10
	ball.rings = 6
	body.mesh = ball
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body)
	if spell == "fire":
		body.material_override = Shapes.flat(Color("fff0b8"))
		body.scale = Vector3.ONE * 0.6
		var flame := Flame.new()
		flame.tall = 0.3 + 0.06 * power
		flame.position.y = -0.12
		add_child(flame)
		add_child(Shapes.trail([Color("fff0b8"), Color("ffb03a"), Color("ee5a1c"), Color("8a2414")], wide * 3.2, 0.24))
	else:
		var skin := ShaderMaterial.new()
		skin.shader = load("res://matter/blob.gdshader")
		skin.set_shader_parameter("wobble", 0.2)
		body.material_override = skin
		add_child(Shapes.trail([Color("f0fbff"), Color("b6e6f7"), Color("6cbfe4"), Color("3f7fc0")], wide * 2.2, 0.2))
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	var from := global_position
	var to := from + way * SPEED * delta
	var hit := Matter.current.ray(from, to, Matter.GROUND | Matter.SMALL | Matter.BIG | Matter.BARRIER | Matter.SHELL)
	if hit and hit.collider is Ward and _bounced < BOUNCES:
		_bounced += 1
		_gone = 0.0
		hit.collider.touched(hit.position, 1.0)
		way = way.bounce(hit.normal)
		global_position = hit.position + way * 0.06
		return
	if hit:
		_strike(hit)
		queue_free()
		return
	global_position = to
	_gone += SPEED * delta
	_since_puff += delta
	if _since_puff > 0.04:
		_since_puff = 0.0
		get_parent().add_child(Shapes.sparks(from, SpellBook.SPELLS[spell].pale, 3, 0.9, 0.5, 0.03, 3.0 if spell == "water" else -0.5))
	if _gone > RANGE or to.y < 0.0:
		Matter.current.puff(to, Color("e8eef2"))
		queue_free()


func _strike(hit: Dictionary) -> void:
	var matter := Matter.current
	var words: Dictionary = SpellBook.SPELLS[spell]
	var at: Vector3 = hit.position + hit.normal * 0.08
	get_parent().add_child(Shapes.sparks(at, words.pale, 26, 4.2, 0.6, 0.04, 6.0))
	get_parent().add_child(Shapes.flash(at + hit.normal * 0.3, words.color, 3.0, 6.0, 0.35))
	Matter.current.puff(at, Color("4d4744") if spell == "fire" else Color("dcecf5"), 0.3)
	if hit.collider is Ward:
		return
	if hit.collider is Thing:
		var thing := hit.collider as Thing
		thing.sleeping = false
		thing.apply_central_impulse(way * minf(1.5 * power, thing.mass * 4.0))
	if spell == "water":
		matter.douse_near(hit.position, 0.6 + 0.2 * power)
		for n in 30:
			var out := Vector3(randf_range(-1, 1), randf_range(0.2, 1.6), randf_range(-1, 1))
			matter.water.add_drop(hit.position + hit.normal * 0.08, out + hit.normal * 0.6, 0.08 * power)
	elif hit.collider is Thing:
		matter.heat(hit.collider)
	else:
		matter.heat_spot(hit.position, hit.normal, matter.stuff_of(hit.collider, hit.position))
