class_name Parcel
extends Node3D
## What is alive about a parcel: it twitches now and then. Thrown, it flies in a
## curve and opens where it first strikes something.

## Metres a second along the ground, and how far it can be thrown.
const FAST := 11.0
const FAR := 18.0

var thing: Thing
var caster: SpellCaster

var _flying := false
var _before := Vector3.ZERO
var _next_twitch := 1.0
var _time := 0.0


## A spell wrapped up. `inside` is what its sheet knew, without the wrapping.
static func of(inside: Dictionary, its_caster: SpellCaster) -> Thing:
	var parcel := Items.make("parcel")
	var words := SpellBook.words(inside.spell, inside.sign)
	parcel.facts.inside = inside
	parcel.facts.model = "parcel_" + str(inside.spell)
	parcel.facts.name = "%s in a parcel" % Manner.title(inside.spell, inside.sign, inside.modifiers)
	parcel.note = "%s, wrapped up. %s Hold Throw to aim, and let go to throw it. It opens where it lands." % [Manner.title(inside.spell, inside.sign, inside.modifiers), words.does]
	parcel.mesh.mesh = ItemModels.mesh(parcel.facts.model)
	var life := Parcel.new()
	life.thing = parcel
	life.caster = its_caster
	parcel.look.add_child(life)
	return parcel


## Throws it so that it comes down there.
func throw_to(goal: Vector3) -> void:
	var from := thing.global_position
	var away := Vector2(goal.x - from.x, goal.z - from.z).length()
	var seconds := clampf(away / FAST, 0.28, 1.6)
	thing.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	thing.linear_damp = 0.0
	thing.linear_velocity = (goal - from) / seconds + Vector3.UP * 4.9 * seconds
	thing.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-5, 5), randf_range(-9, 9))
	thing.look.add_child(Shapes.trail(_tones(), 0.16, 0.26))
	_before = from
	_flying = true


func _physics_process(_delta: float) -> void:
	if not _flying or Matter.current.paused or not thing.is_inside_tree():
		return
	var now := thing.middle()
	# Its middle never quite gets to the ground.
	var on := now + thing.linear_velocity / 60.0 + thing.linear_velocity.normalized() * 0.14
	var hit := Matter.current.ray(_before, on, Matter.GROUND | Matter.SMALL | Matter.BIG | Matter.BARRIER | Matter.SHELL, [thing.get_rid()])
	var way := thing.linear_velocity.normalized()
	if hit:
		_flying = false
		caster.open_parcel(thing, hit.position, hit.normal, way, hit.collider)
	elif now.y < 0.0:
		_flying = false
		caster.open_parcel(thing, Vector3(now.x, 0.0, now.z), Vector3.UP, way)
	_before = now


func _process(delta: float) -> void:
	_time += delta
	if _time > _next_twitch + 0.45:
		_time = 0.0
		_next_twitch = randf_range(0.9, 3.2)
	var kick := clampf((_time - _next_twitch) / 0.45, 0.0, 1.0)
	var hop := absf(sin(kick * PI * 2.0)) * (1.0 - kick)
	thing.mesh.position.y = 0.018 * hop
	thing.mesh.rotation = Vector3(0.12 * sin(kick * 17.0), 0.0, 0.16 * sin(kick * 23.0)) * (1.0 - kick)


func _tones() -> Array[Color]:
	var tones: Array[Color] = []
	tones.assign(Comet.TONES[thing.facts.inside.spell])
	return tones
