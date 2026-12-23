class_name Flight
extends Node3D
## An element on its way from the hand to where it lands: the squares of its effect, which
## this moves along, and a light for what glows. It lands on the first thing in its way.
## Lightning never flies: it is there at once. How fast each of them goes is on its card.

## Where it ended: {position, normal, collider} on something solid, {position, water} on
## open water, and only {position} when its way ended in the air. Where it went into a cloud
## that is the place under the cloud, and `up` is where in the air. `way` is how it was going.
signal landed(hit: Dictionary, way: Vector3)

## Thrown straight and fast, it is this many times as fast, and nothing pulls it down.
const FAST := 2.2
const SOLID := Matter.GROUND | Matter.BIG | Matter.SMALL
## It ends in the air once it has gone this many times as far as it was thrown.
const OVERSHOOTS := 1.4
## How big what rides along is, beside what flies.
const RIDES_AS := 0.7


## Where it is and how it goes. This is all there is to its way, so that the same steps
## show where it would land before it is thrown.
class Going:
	extends RefCounted
	var element := ""
	## It runs through the ground, as Earth does.
	var through_ground := false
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
	## The cloud that it was thrown at. It ends in there.
	var into: Cloud

	## One step on. Returns nothing while it is on its way, and then where it ended.
	func step(seconds: float) -> Dictionary:
		if through_ground:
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
		if is_instance_valid(into) and into.holds(at):
			return into.met_at(at)
		var top := matter.water_top(at)
		if at.y < top:
			at.y = top
			return {position = at, water = true}
		if gone > far * OVERSHOOTS:
			return {position = at}
		return {}

	## Through the ground to where it was sent. A wall or an edge stops it.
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
## The effect that it is seen as, if it isn't an element from a hand but a lump that a
## reaction has thrown.
var looks := ""

var _squares: Flecks
var _riding: Array[Flecks] = []
var _glow: Glow
## The time on the squares' clock up to which it has moved.
var _clock := 0.0
var _began := 0.0
var _has_landed := false


## How something leaves `from` so that it comes down at `to`: in a low arc, or straight
## and fast. What goes through the ground begins there.
static func thrown(element: String, from: Vector3, to: Vector3, straight: bool, far: float, past: Array[RID]) -> Going:
	var made := Going.new()
	var flies: Dictionary = Cards.of(element).flies
	var pace: float = flies.speed * (FAST if straight else 1.0)
	var off := to - from
	made.element = element
	made.at = from
	made.to = to
	made.far = far
	made.past = past
	made.through_ground = flies.has("through_ground")
	if made.through_ground:
		var under := Matter.current.ray(from, from + Vector3.DOWN * 3.0, Matter.GROUND, past)
		made.at = under.position if under else from
		made.speed = Vector3(off.x, 0.0, off.z).normalized() * pace
	elif straight or flies.falls == 0.0:
		made.speed = off.normalized() * pace
	else:
		# It keeps its pace over the ground, and goes up as much as it has to.
		var level := Vector3(off.x, 0.0, off.z)
		var seconds := maxf(level.length() / pace, 0.12)
		made.falls = flies.falls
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
	if looks:
		# Turned a little, so that what falls behind it doesn't stop at its own height.
		_squares = Flecks.burst(looks, going.at, big, Vector3(0.05, 1.0, 0.0).normalized(), going.speed)
	else:
		_squares = Flecks.lasting("fly " + going.element, going.at, big, going.speed)
	_squares.going = going.speed
	add_child(_squares)
	for element in with:
		# Lightning has no way of its own. It rides along as sparks.
		var rides := Flecks.lasting(Cards.of(element).flies.get("rides_as", "fly " + element) as String, going.at, big * RIDES_AS, going.speed)
		rides.going = going.speed
		add_child(rides)
		_riding.append(rides)
	_clock = Flecks.now
	_began = Flecks.now
	# The brightest of what is in it lights its way.
	var lit := going.element
	for element in with:
		if _glows(element) > _glows(lit):
			lit = element
	if _glows(lit) > 0.0:
		_glow = Glow.new(LineMarks.color(lit), _glows(lit), 4.0)
		add_child(_glow)


static func _glows(element: String) -> float:
	return Cards.of(element).light.get("flying", 0.0)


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
