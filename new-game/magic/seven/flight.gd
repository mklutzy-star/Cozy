class_name Flight
extends Node3D
## An element on its way from the hand to where it lands: the squares of its effect, which
## this moves along, and a light for what glows. It lands on the first thing in its way.
## Lightning never flies: it is there at once.

## Where it ended: {position, normal, collider} on something solid, {position, water} on
## open water, and only {position} when its way ended in the air. `way` is how it was going.
signal landed(hit: Dictionary, way: Vector3)

## Metres a second on its way, and how hard it is pulled down, in metres a second squared.
## Earth runs along the ground.
const SPEEDS := {"fire": [14.0, 5.0], "water": [11.0, 9.8], "air": [16.0, 0.0], "ice": [14.0, 0.0], "nature": [9.0, 7.0], "earth": [10.0, 0.0]}
## Thrown straight and fast, it is this many times as fast, and nothing pulls it down.
const FAST := 2.2
const SOLID := Matter.GROUND | Matter.BIG | Matter.SMALL
## It ends in the air once it has gone this many times as far as it was thrown.
const OVERSHOOTS := 1.4
## What gives light on its way: the colour and how strong.
const GLOWS := {"fire": 1.3, "ice": 0.5, "nature": 0.3, "lightning": 1.0}
## How the other elements of a line show on what flies. Lightning has no way of its own,
## so it rides along as sparks: thin streaks in its own tones.
const RIDES := {"lightning": "fly ice, ice as lightning"}
## How big what rides along is, beside what flies.
const RIDES_AS := 0.7


## Where it is and how it goes. This is all there is to its way, so that the same steps
## show where it would land before it is thrown.
class Going:
	extends RefCounted
	var element := ""
	var at := Vector3.ZERO
	## Metres a second now.
	var speed := Vector3.ZERO
	var falls := 0.0
	## Where it was sent, and how far that is.
	var to := Vector3.ZERO
	var far := 25.0
	var gone := 0.0
	## What it passes through: whoever threw it.
	var past: Array[RID] = []

	## One step on. Returns nothing while it is on its way, and then where it ended.
	func step(seconds: float) -> Dictionary:
		if element == "earth":
			return _run_on(seconds)
		var matter := Matter.current
		var before := at
		# As it falls in truth, so that a long step ends where many short ones would.
		at += speed * seconds + Vector3.DOWN * (0.5 * falls * seconds * seconds)
		speed.y -= falls * seconds
		gone += before.distance_to(at)
		var hit := matter.ray(before, at, SOLID, past)
		if hit:
			at = hit.position
			return hit
		var top := matter.water_top(at)
		if at.y < top:
			at.y = top
			return {position = at, water = true}
		if gone > far * OVERSHOOTS:
			return {position = at}
		return {}

	## Earth runs through the ground to where it was sent. A wall or an edge stops it.
	func _run_on(seconds: float) -> Dictionary:
		var matter := Matter.current
		var level := Vector3(to.x - at.x, 0.0, to.z - at.z)
		var pace := speed.length()
		var move := level.normalized() * minf(pace * seconds, level.length())
		var knee := at + Vector3.UP * 0.35
		var wall := matter.ray(knee, knee + move.normalized() * (move.length() + 0.25), Matter.GROUND | Matter.BIG, past)
		var next := at + move
		var under := matter.ray(next + Vector3.UP * 1.0, next + Vector3.DOWN * 2.5, Matter.GROUND, past)
		if wall and wall.normal.y < 0.5 or under.is_empty():
			return matter.ray(at + Vector3.UP * 0.5, at + Vector3.DOWN * 1.0, Matter.GROUND, past)
		gone += at.distance_to(under.position)
		at = under.position
		speed = level.normalized() * pace
		if level.length() <= pace * seconds + 0.01 or gone > far * OVERSHOOTS:
			return under
		return {}


var going: Going
var big := 1.0
## The other elements of the line, which show on it as it flies.
var with: Array[String] = []

var _squares: Flecks
var _riding: Array[Flecks] = []
var _glow: Glow
## The time on the squares' clock up to which it has moved.
var _clock := 0.0
var _began := 0.0
var _has_landed := false


## How something leaves `from` so that it comes down at `to`: in a low arc, or straight
## and fast. Earth begins on the ground.
static func thrown(element: String, from: Vector3, to: Vector3, straight: bool, far: float, past: Array[RID]) -> Going:
	var made := Going.new()
	var facts: Array = SPEEDS[element]
	var pace: float = facts[0] * (FAST if straight else 1.0)
	var off := to - from
	made.element = element
	made.at = from
	made.to = to
	made.far = far
	made.past = past
	if element == "earth":
		var under := Matter.current.ray(from, from + Vector3.DOWN * 3.0, Matter.GROUND, past)
		made.at = under.position if under else from
		made.speed = Vector3(off.x, 0.0, off.z).normalized() * pace
	elif straight or facts[1] == 0.0:
		made.speed = off.normalized() * pace
	else:
		# It keeps its pace over the ground, and goes up as much as it has to.
		var level := Vector3(off.x, 0.0, off.z)
		var seconds := maxf(level.length() / pace, 0.12)
		made.falls = facts[1]
		made.speed = level / seconds + Vector3.UP * (off.y / seconds + 0.5 * made.falls * seconds)
	return made


## The way it would take, and where that ends: {points, hit}.
static func foreseen(made: Going) -> Dictionary:
	var points := PackedVector3Array([made.at])
	var hit := {}
	for n in 240:
		hit = made.step(1.0 / 30.0)
		points.append(made.at)
		if hit:
			break
	return {points = points, hit = hit if hit else {position = made.at}}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_position = going.at
	# Its squares are its own, so that they begin at this very moment. What they leave
	# behind is reckoned from their clock, and so this moves by that clock too.
	_squares = Flecks.lasting("fly " + going.element, going.at, big, going.speed)
	_squares.going = going.speed
	add_child(_squares)
	for element in with:
		var rides := Flecks.lasting(RIDES.get(element, "fly " + element), going.at, big * RIDES_AS, going.speed)
		rides.going = going.speed
		add_child(rides)
		_riding.append(rides)
	_clock = Flecks.now
	_began = Flecks.now
	# The brightest of what is in it lights its way.
	var lit := going.element
	for element in with:
		if (GLOWS.get(element, 0.0) as float) > (GLOWS.get(lit, 0.0) as float):
			lit = element
	if GLOWS.has(lit):
		_glow = Glow.new(LineMarks.color(lit), GLOWS[lit], 4.0)
		add_child(_glow)


## Where the squares that began with it are drawn now. While it flies straight that is
## where it left from, however long a frame takes.
func tail() -> Vector3:
	return _squares.global_position - going.speed * (Flecks.now - _began)


func _process(_delta: float) -> void:
	var seconds := Flecks.now - _clock
	_clock = Flecks.now
	if seconds <= 0.0 or _has_landed:
		return
	var hit := going.step(seconds)
	global_position = going.at
	_squares.going = going.speed
	_squares.global_position = going.at
	for rides in _riding:
		rides.going = going.speed
		rides.global_position = going.at
	if hit:
		_has_landed = true
		# What it left on its way lives out its time, and then this is over.
		_squares.finish()
		_squares.tree_exited.connect(queue_free)
		for rides in _riding:
			rides.finish()
		if _glow:
			_glow.queue_free()
		landed.emit(hit, going.speed)
