class_name Aura
extends Node3D
## What light, dark, dust and so on do to the place round them. A ball that stays carries
## one with it, and one that breaks leaves one behind for a while.

## Their names in Ball.DOES, and which of those the end of a beam has too.
const KINDS: Array[String] = ["shine", "hide", "memory", "dust", "rainbow"]
const AT_ENDS: Array[String] = ["shine", "memory", "dust"]

## How far back along a beam it still reaches the ground.
const ALONG := 7.0

var cast: PageCast
var ball: Ball
## How big the spell is as Ball counts it, and how many times as strong.
var size := 0
var power := 1.0
## The ball or the beam that carries it, or null for one that was left behind.
var carrier: Node3D
## With Area, how far that reaches.
var wide := 0.0
## How far it reaches, in metres, once it has spread out.
var reach := 4.0
## How much of that is there, from 0 to 1.
var grown := 0.0
## Seconds until it goes by itself.
var lasts := INF
## Seconds to spread out, and to draw in again.
var spreads := 0.6
## For a beam, where the part of it begins that reaches the ground. Otherwise its middle.
var from := Vector3.ZERO

var _age := 0.0
var _is_leaving := false


static func of(id: String) -> Aura:
	match id:
		"shine":
			return Shine.new()
		"hide":
			return Darkness.new()
		"memory":
			return Memory.new()
		"dust":
			return Dust.new()
		"rainbow":
			return Rainbow.new()
	return null


## For a ball that carries it.
func carried_by(piece: SpellBall) -> Aura:
	carrier = piece
	cast = piece.cast
	ball = piece.ball
	_take_on(piece)
	return self


## For a beam, which has it where it ends.
func at_end_of(beam: SpellLaser) -> Aura:
	carried_by(beam.ball)
	carrier = beam
	return self


## For one that goes with another.
func beside(other: Aura) -> Aura:
	for part: String in ["cast", "ball", "size", "power", "carrier", "wide", "lasts", "position"]:
		set(part, other.get(part))
	return self


## For one that is left where a spell touches something.
func left_by(touch: Touch) -> Aura:
	cast = touch.cast
	ball = touch.ball
	size = touch.size
	power = touch.power
	wide = touch.wide
	position = touch.at + touch.normal * minf(touch.radius, 0.6)
	lasts = maxf(ball.lives(false, 0), 0.0)
	return self


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_follow()
	_measure()


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	if _age > lasts or lasts == INF and not is_instance_valid(carrier):
		leave()
	_follow()
	if not _is_leaving and _has_changed():
		_measure()
	grown = move_toward(grown, 0.0 if _is_leaving else 1.0, delta / spreads)
	if grown <= 0.0 and _is_leaving:
		queue_free()
		return
	_go(delta)


func _has_changed() -> bool:
	if not is_instance_valid(carrier):
		return false
	var piece: Variant = carrier.ball if carrier is SpellLaser else carrier
	return is_instance_valid(piece) and _take_on(piece)


## The page can make its ball bigger, stronger or wider later on. True if it has.
func _take_on(piece: SpellBall) -> bool:
	var ring := PageCast.edge(piece.group) + PagePlan.reach(piece.group.orders) if piece.group.orders.area > 0 else 0.0
	if size == piece.size and power == piece.power and is_equal_approx(wide, ring):
		return false
	size = piece.size
	power = piece.power
	wide = ring
	return true


## Works out how far it reaches.
func _measure() -> void:
	pass


## What it does all the time.
func _go(_delta: float) -> void:
	pass


func _follow() -> void:
	if is_instance_valid(carrier) and carrier.is_inside_tree() and not _is_leaving:
		global_position = carrier.end() if carrier is SpellLaser else (carrier as SpellBall).heart()
	from = (carrier as SpellLaser).before(ALONG) if is_instance_valid(carrier) and carrier is SpellLaser else global_position


## How far it reaches now, in metres.
func now() -> float:
	return reach * sqrt(grown)


func is_here(at: Vector3) -> bool:
	return global_position.distance_to(at) < now()


## It draws in and is gone.
func leave() -> void:
	_is_leaving = true
