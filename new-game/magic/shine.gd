class_name Shine
extends Aura
## The light of a spell. What is hidden shows in it: old footprints, and marks that somebody
## has left. The ball that carries it gives the light itself.

## How big the star is that a ball of light leaves where it breaks, and how it bobs.
const STAR := 0.07
const BOBS := 0.08
## How far round the end of a beam it reaches, and how far back along it.
const SPOT := 1.5
const ALONG := 7.0

static var all: Array[Shine] = []

## Light and dark together don't show it golden, but pale.
var is_memory := false
## For a beam, where the part of it begins that lights up the ground. Otherwise its middle.
var from := Vector3.ZERO

var _glow: Glow
var _star: SpellLook
var _base := Vector3.ZERO


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	super()
	from = global_position
	_base = global_position
	Traces.wake(cast.world)
	if carrier == null and not is_memory:
		_leave_a_star()


func _measure() -> void:
	if carrier is SpellLaser:
		reach = SPOT * sqrt(power)
		return
	reach = maxf(ball.strength("memory" if is_memory else "shine", size, power), wide)
	if carrier:
		reach += PageCast.edge((carrier as SpellBall).group) - (carrier as SpellBall).group.radius


func _leave_a_star() -> void:
	_star = SpellLook.new(Ball.of(["light"]), STAR)
	_star.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_star)
	_glow = Glow.new(_star.glow_color, 1.5 * sqrt(power), reach * 1.6)
	add_child(_glow)


func _go(_delta: float) -> void:
	if _star:
		global_position = _base + Vector3.UP * (0.25 * sqrt(grown) + BOBS * sin(_age * 1.7))
		from = global_position
		_star.radius = maxf(STAR * grown, 0.004)
		_glow.energy = 1.5 * sqrt(power) * grown


func _follow() -> void:
	super()
	if not is_instance_valid(carrier):
		return
	from = carrier.before(ALONG) if carrier is SpellLaser else global_position


## How much of it falls on a place, from 0 to 1.
static func on(at: Vector3) -> float:
	var most := 0.0
	for one in all:
		if one.grown > 0.0:
			most = maxf(most, 1.0 - Geometry3D.get_closest_point_to_segment(at, one.from, one.global_position).distance_to(at) / one.now())
	return most
