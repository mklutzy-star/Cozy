class_name Bolt
extends Node3D
## Fire or water thrown in a straight line. Whatever it strikes decides what
## happens next.

const SPEED := 17.0
const RANGE := 30.0
## How often it can fly back from a barrier.
const BOUNCES := 4

var casting: Casting
var way := Vector3.FORWARD

var _gone := 0.0
var _bounced := 0
var _since_puff := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var power := casting.power
	var wide := (0.09 + 0.025 * power) * clampf(sqrt(casting.strength), 0.7, 1.7)
	add_child(Comet.new(casting.spell, wide))
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	var from := global_position
	var speed := SPEED * clampf(sqrt(casting.strength), 0.8, 1.6)
	var to := from + way * speed * delta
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
	_gone += speed * delta
	_since_puff += delta
	if _since_puff > 0.04:
		_since_puff = 0.0
		get_parent().add_child(Shapes.sparks(from, casting.words.pale, 3, 0.9, 0.5, 0.03, 3.0 if casting.spell == "water" else -0.5))
	if _gone > RANGE or to.y < 0.0:
		Matter.current.puff(to, Color("e8eef2"))
		queue_free()


func _strike(hit: Dictionary) -> void:
	var matter := Matter.current
	var words := casting.words
	var hard := casting.power * casting.strength
	var at: Vector3 = hit.position + hit.normal * 0.08
	get_parent().add_child(Shapes.sparks(at, words.pale, 26, 4.2, 0.6, 0.04, 6.0))
	get_parent().add_child(Shapes.flash(at + hit.normal * 0.3, words.color, 3.0, 6.0, 0.35))
	Matter.current.puff(at, Color("4d4744") if casting.spell == "fire" else Color("dcecf5"), 0.3)
	if hit.collider is Ward:
		return
	casting.target = {things = [] as Array[Thing], at = hit.position, normal = hit.normal, stuff = matter.stuff_of(hit.collider, hit.position), from = casting.hand}
	casting.things.clear()
	if hit.collider is Thing:
		var thing := hit.collider as Thing
		casting.things.append(thing)
		thing.sleeping = false
		thing.apply_central_impulse(way * minf(1.5 * hard, thing.mass * 4.0))
	if casting.spell == "water":
		matter.douse_near(hit.position, 0.6 + 0.2 * hard, casting.manner)
		for n in 30:
			var out := Vector3(randf_range(-1, 1), randf_range(0.2, 1.6), randf_range(-1, 1))
			matter.water.add_drop(hit.position + hit.normal * 0.08, out + hit.normal * 0.6, 0.08 * hard)
	elif hit.collider is Thing:
		matter.heat(hit.collider, casting.manner)
	else:
		matter.heat_spot(hit.position, hit.normal, casting.target.stuff, casting.manner)
	SpellEffects.landed(casting)
