class_name SpellDoor
extends Node3D
## A hole in space: one end of a way through. Balls of space that the page sends different
## ways each open one, and what goes into one comes out of the next, clockwise round the
## page. The ends are the same place, so it comes out on the far side and keeps going the way
## it went, turned by as much as the page turned the balls. A hole in space is round from
## every side, so it can be walked into from anywhere, and it only takes what moves towards it.

## The detective fits into one with this radius.
const ROOM := 0.8
## What comes out is this far clear of it.
const CLEAR := 0.4
## Slower than this, nothing goes in.
const CREEPS := 0.25
## Seconds before the same thing goes through again.
const RESTS := 0.15
## Nothing comes out slower than this.
const LEAVES := 1.2
## Things vanish this deep in a big one, as a share of its radius.
const DEEP := 0.45
## The detective, from their middle to their side, and how tall they are.
const WIDE := 0.3
const TALL := 1.7
## How far they may drop when they come out.
const DROP := 3.0
## Litres a second that run through it for each part of water, and in how many drops. Uphill
## it is half of that.
const POURS := 5.0
const DROPS := 30.0
## What Area calls in is there in this many seconds.
const CALLS := 0.45
## One with earth in it gets through a wall of this many metres. It looks for the other side
## in steps like this.
const THROUGH := 3.0
const LOOKS := 0.2

static var all: Array[SpellDoor] = []

var cast: PageCast
var group: PageCast.Group
var balls: Array[SpellBall] = []
## The one that it goes with.
var ball: SpellBall
## From its middle to its sides, and how round its edges are.
var half := Vector3.ONE
var bend := 1.0
## Which way is ahead at this end.
var turn := Basis.IDENTITY
## Out of the wall or the floor that it sits on, and how far its middle is from that. Zero in
## the air.
var normal := Vector3.ZERO
var over := 0.0
## Which way round the page it went, and which of the balls that went there it is.
var number := 0
var lane := 0
## Where it leads. Null while it is shut.
var to: SpellDoor
var skin: DoorSkin

var _player: Player
## What its skin shows. Another ball may bring more into it.
var _shown: Ball
var _view: DoorView
var _is_round := true
var _is_leaving := false
## Seconds until a thing that has just come through can go in again, by its id.
var _rested: Dictionary[int, float] = {}
## Which side the detective came in from.
var _from := Vector3.ZERO
var _was_outside := false
var _since_told := 9.0
var _shut_for := 0.0
var _poured := 0.0
## Litres that are on their way to the next drop.
var _held := 0.0


func _init(of: Array[SpellBall] = []) -> void:
	if of.is_empty():
		return
	balls = of
	@warning_ignore("integer_division")
	ball = of[of.size() / 2]
	cast = ball.cast
	group = ball.group
	_player = cast.player
	_is_round = balls.size() == 1
	number = ball.nth() if group.how == "circle" else group.number
	lane = 0 if group.how == "circle" else ball.lane() if _is_round else group.lane
	turn = group.turn
	normal = ball.sits_on()
	var ahead := turn * Vector3.FORWARD
	if absf(normal.y) < 0.5 and ahead.dot(normal) < -0.1:
		# It went into a wall, so ahead is back out of that.
		ahead = ahead.bounce(normal)
		turn = Basis(Vector3.UP, atan2(-ahead.x, -ahead.z))


func _enter_tree() -> void:
	all.append(self)
	cast.doors.append(self)


func _exit_tree() -> void:
	all.erase(self)
	cast.doors.erase(self)


func _ready() -> void:
	if _is_round:
		_follow()
	else:
		half = SpellField.room_for(group)
		bend = group.radius
		global_transform = Transform3D(turn, group.middle())
	reset_physics_interpolation()
	if normal:
		var under := Matter.current.ray(global_position, global_position - normal * half.y * 1.5, Matter.GROUND | Matter.BIG)
		over = global_position.distance_to(under.position) if under else half.y
	for one in balls:
		one.look.visible = false
	_dress()
	skin.open(DoorSkin.SHUT)


func _dress() -> void:
	_shown = ball.ball
	if skin:
		skin.queue_free()
	if _view:
		_view.queue_free()
		_view = null
	skin = DoorSkin.new(Vector2(half.x, half.y) / scale.y, bend, _shown, _player, _is_round)
	add_child(skin)
	if _shown.can("window"):
		_view = DoorView.new(self)
		add_child(_view)


## The one that this ball opened, or null.
static func made_by(one: SpellBall) -> SpellDoor:
	for door in all:
		if one in door.balls:
			return door
	return null


func _follow() -> void:
	# Its skin was made for the size it had then.
	var wide := ball.radius
	if skin == null:
		bend = wide
	else:
		scale = Vector3.ONE * wide / bend
	half = Vector3.ONE * wide
	global_position = ball.global_position


func _physics_process(delta: float) -> void:
	if Matter.current.paused or _is_leaving:
		return
	balls = balls.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.is_inside_tree() and not one.is_queued_for_deletion())
	if balls.is_empty():
		leave()
		return
	if _is_round:
		_follow()
	if ball.ball != _shown:
		_dress()
		skin.open(1.0 if to else DoorSkin.SHUT, 0.2)
	var was := to
	to = _other_end()
	if to and not was:
		_open()
	elif was and not to:
		skin.open(DoorSkin.SHUT)
	if to == null:
		_wait_for_it(delta)
		return
	_since_told += delta
	_take_things(delta)
	_take_the_detective()
	if ball.ball.can("pour"):
		_pour(delta)


# --- Where it leads ---------------------------------------------------------------------

func is_there() -> bool:
	return not _is_leaving and balls.any(func(one: Variant) -> bool: return is_instance_valid(one) and one.is_there())


## The next one round the page. On a circle, the one on the other side of it.
func _other_end() -> SpellDoor:
	if not is_there():
		return null
	var others := cast.doors.filter(func(door: SpellDoor) -> bool: return door.is_there())
	var loop := others.filter(func(door: SpellDoor) -> bool: return door.lane == lane)
	if loop.size() < 2:
		# The one that it belongs with has gone, so any other will do.
		loop = others
	if loop.size() < 2:
		return null
	loop.sort_custom(func(a: SpellDoor, b: SpellDoor) -> bool: return a.number < b.number or a.number == b.number and a.lane < b.lane)
	@warning_ignore("integer_division")
	return loop[(loop.find(self) + (loop.size() / 2 if group.how == "circle" else 1)) % loop.size()]


func _open() -> void:
	skin.open(1.0)
	cast.world.add_child(Shapes.sparks(global_position, SpellLook.TONES.space[1], 20, 3.0 + half.y * 2.0, 0.5, 0.03 + half.y * 0.02, 0.0))
	cast.world.add_child(Shapes.flash(global_position, SpellLook.TONES.space[1], 2.0, 4.0 + half.y * 2.0, 0.4))


func _wait_for_it(delta: float) -> void:
	_shut_for += delta
	if _shut_for > 2.5 and is_there() and not SpellBall.all.any(func(one: SpellBall) -> bool: return one.cast == cast and one.is_moving()):
		_shut_for = -INF
		if cast.doors.size() == 1:
			cast.say("It leads nowhere", "A door needs another end. The other ball is gone.")


## Which way something goes at the other end that goes this way here. What would go into the
## wall or straight down into the floor that it sits on is thrown back from that.
func turned(way: Vector3) -> Vector3:
	var out := to.turn * turn.inverse() * way
	return out.bounce(to.normal) if out.normalized().dot(to.normal) < (0.0 if absf(to.normal.y) < 0.5 else -0.5) else out


## Where something comes out at the other end that goes in here, and how it goes then: {at,
## going}.
func through(at: Vector3, going: Vector3, size := 0.0) -> Dictionary:
	var out := turned(going)
	var off := to.turn * turn.inverse() * (at - global_position) * (to.half.y / half.y)
	if to.normal and absf(to.normal.y) < 0.5:
		# Not out of the middle of the wall.
		off -= to.normal * minf(off.dot(to.normal), 0.0)
	var from := to.global_position + off
	var place := to.leave_by(from, out.normalized(), size + CLEAR)
	if to.normal and out.dot(to.normal) < 0.0 and (place - to.global_position).dot(to.normal) < size + 0.05 - to.over:
		# It would be in the floor by then, so it comes out level.
		out = out.slide(to.normal).normalized() * out.length()
		place = to.leave_by(from, out.normalized(), size + CLEAR)
	return {at = place, going = out}


## How far a place is from its edge. Less than 0 is inside.
func away(at: Vector3) -> float:
	return FieldSkin.away(turn.inverse() * (at - global_position), half, half.x if _is_round else bend)


## On from a place in it, this way, until that is clear of it.
func leave_by(from: Vector3, way: Vector3, clear: float) -> Vector3:
	var at := from
	for n in 40:
		var more := clear - away(at)
		if more < 0.01:
			break
		at += way * maxf(more, 0.02)
	return at


## Something this big fits, measured from its middle. Strength lets through what is bigger
## than the hole.
func fits(size: float) -> bool:
	var hole := minf(half.x, half.y)
	if to:
		hole = minf(hole, minf(to.half.x, to.half.y))
	return size < hole * 1.25 * ball.power


## The first open one that something goes into on its way from one place to another.
static func on_the_way(from: Vector3, there: Vector3, size := 0.0) -> SpellDoor:
	var best: SpellDoor = null
	for door in all:
		if door.to and door.fits(size) and door.meets(from, there, 0.0) and (best == null or from.distance_to(door.global_position) < from.distance_to(best.global_position)):
			best = door
	return best


## True if that goes into it, at least this deep. It may be stretched to so many times its size.
func meets(from: Vector3, there: Vector3, deep: float, stretch := 1.0) -> bool:
	var way := there - from
	if way.dot(global_position - from) <= 0.0:
		return false
	if _is_round:
		return Geometry3D.get_closest_point_to_segment(global_position, from, there).distance_to(global_position) < half.x * stretch - deep
	for n in 5:
		if away(from.lerp(there, n / 4.0)) < -minf(deep, half.z * 0.9):
			return true
	return false


## The face on the other side of a wall that isn't thicker than this lets it be, with a floor
## under it: {position, normal, collider}. Empty if there is nothing there but more wall.
static func far_side(hit: Dictionary) -> Dictionary:
	var body := hit.collider as CollisionObject3D
	if body == null or body is Thing or not body.collision_layer & Matter.GROUND or absf(hit.normal.y) > 0.5:
		return {}
	var way := -Vector3(hit.normal.x, 0, hit.normal.z).normalized()
	var space := Matter.current.get_world_3d().direct_space_state
	for n in range(1, ceili(THROUGH / LOOKS) + 1):
		# From inside the wall no face looks this way, so the first one that does is the
		# other side.
		var beyond: Vector3 = hit.position + way * (n * LOOKS + 0.1)
		var back := PhysicsRayQueryParameters3D.create(beyond, hit.position - way * 0.05, Matter.GROUND)
		back.hit_back_faces = false
		var face := space.intersect_ray(back)
		if face.is_empty() or face.normal.dot(way) < 0.5:
			continue
		var before: Vector3 = face.position + way * 0.5
		if Matter.current.ray(face.position + way * 0.03, before, Matter.GROUND):
			continue
		if Matter.current.ray(before, before + Vector3.DOWN * 5.0, Matter.GROUND):
			return {position = face.position, normal = face.normal, collider = face.collider}
	return {}


# --- Loose things ---------------------------------------------------------------------------

func _take_things(delta: float) -> void:
	for id: int in _rested.keys():
		_rested[id] -= delta
		if _rested[id] <= 0.0:
			_rested.erase(id)
	var reach := half.length() * maxf(ball.power, 1.0)
	# It stands on the ground, and what rolls along that goes in too.
	var stands := normal.y > 0.5
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or thing.sleeping or thing.freeze or _rested.has(thing.get_instance_id()):
			continue
		var going := thing.linear_velocity
		var middle := thing.middle()
		if going.length() < CREEPS or middle.distance_to(global_position) > reach + going.length() * delta * 2.0:
			continue
		var from := middle
		if stands and from.y < global_position.y and from.y > global_position.y - half.y:
			from.y = global_position.y
			going.y = 0.0
		var through_it := fits(thing.half_size())
		if not meets(from, from + going * delta * 1.5, half.y * DEEP if half.y > ROOM * 0.6 else 0.0, _stretched(thing.half_size()) if through_it else 1.0):
			continue
		if through_it:
			send(thing)
		else:
			# Too big. It bumps against the rim.
			var out := (middle - global_position).normalized()
			thing.linear_velocity = thing.linear_velocity.bounce(out) * 0.4 + out * 0.4
			skin.ring(middle)
			_rest(thing)


func _rest(thing: Thing) -> void:
	_rested[thing.get_instance_id()] = RESTS


## How far a strong one gives way when the detective pushes into it.
func _gives() -> float:
	return half.y * (1.25 * ball.power if ball.power > 1.0 else 1.0)


## How many times its size it is for as long as something this big goes through.
func _stretched(size: float) -> float:
	return maxf(size / minf(half.x, half.y), 1.0)


## Something goes in here and comes out at the other end. What else is in the spell gets on
## it on the way.
func send(thing: Thing) -> void:
	var middle := thing.middle()
	var size := minf(thing.half_size(), to.half.y)
	var out := to.make_room(through(middle, thing.linear_velocity, size * 0.7), size * 0.7, [thing.get_rid()])
	_rest(thing)
	if out.is_empty():
		thing.linear_velocity = -thing.linear_velocity * 0.5
		return
	var by := to.turn * turn.inverse()
	var at := thing.global_transform
	skin.ring(middle)
	skin.stretch(_stretched(thing.half_size()))
	to.skin.stretch(to._stretched(thing.half_size()))
	thing.global_transform = Transform3D(by * at.basis, out.at + by * (at.origin - middle))
	thing.linear_velocity = (out.going as Vector3).normalized() * maxf(out.going.length(), LEAVES)
	thing.angular_velocity = by * thing.angular_velocity
	thing.sleeping = false
	thing.reset_physics_interpolation()
	to.passed(out.at)
	to._rest(thing)
	var touch := Touch.of(ball, {position = out.at, normal = Vector3.UP, collider = thing})
	touch.only = thing
	touch.is_trail = true
	touch.gentle = true
	touch.share = 0.05
	touch.go()


## Something has come out here.
func passed(at: Vector3) -> void:
	skin.ring(at)
	cast.world.add_child(Shapes.sparks(at, SpellLook.TONES.space[1], 8, 2.0, 0.35, 0.03, 0.0))


## Straight on if there is room for it, or else another way out: {at, going}, or empty.
func make_room(out: Dictionary, size: float, past: Array[RID] = []) -> Dictionary:
	var fast: float = maxf(out.going.length(), LEAVES)
	var ways: Array[Vector3] = [out.going.normalized()]
	if normal:
		ways.append(normal)
	ways.append_array([turn * Vector3.FORWARD, turn * Vector3.BACK, turn * Vector3.RIGHT, turn * Vector3.LEFT, Vector3.UP])
	for way in ways:
		var at: Vector3 = out.at if way == ways[0] else leave_by(global_position, way, size + CLEAR)
		var wall := Matter.current.ray(global_position, at + way * size, Matter.GROUND | Matter.BIG | Matter.BARRIER, past)
		if wall.is_empty():
			return {at = at, going = way * fast}
		var room := global_position.distance_to(wall.position) - size
		if room > minf(half.y, size + 0.1):
			return {at = global_position + way * room, going = way * fast}
	return {}


## Area calls something in from outside. It flies there in a curve.
func call_in(thing: Thing) -> void:
	if to == null or thing.freeze or not fits(thing.half_size()):
		return
	thing.sleeping = false
	thing.linear_velocity = (global_position - thing.middle()) / CALLS + Vector3.UP * PageCast.WEIGHT * CALLS / 2.0


## The nearest open one of a spell.
static func nearest(of: PageCast, at: Vector3) -> SpellDoor:
	var best: SpellDoor = null
	for door in of.doors:
		if door.to and (best == null or door.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = door
	return best


# --- The detective ------------------------------------------------------------------------------

## They walk into it from any side, and are through once they reach its middle.
func _take_the_detective() -> void:
	if minf(_gives(), to._gives()) < ROOM * 0.95 or minf(half.x, to.half.x) < WIDE and not _is_round or _player.passing or _player.seat or _player.stalk:
		return
	var off := _player.global_position - global_position
	# From its middle to whatever of them is nearest to that.
	var high := clampf(0.0, off.y + WIDE, off.y + TALL - WIDE)
	off.y = 0.0
	var wide := _stretched(ROOM)
	if absf(high) > half.y * wide or away(global_position + off) > half.x * (wide - 1.0):
		_was_outside = true
		_from = Vector3.ZERO
		return
	if not _was_outside:
		# It opened round them, and that takes them nowhere.
		return
	if _from == Vector3.ZERO:
		_from = off.normalized() if _is_round else turn.z * signf(off.dot(turn.z))
	var short := off.dot(_from)
	# What it stands on may keep them from its middle. Then as far as they get is enough.
	if short > 0.1 and not (_player.is_on_wall() and _player.get_wall_normal().dot(_from) > 0.5):
		return
	var out := _somewhere_to_stand(-_from if _player.velocity.length() < 0.5 else Vector3(_player.velocity.x, 0, _player.velocity.z).normalized())
	if out.is_empty():
		_player.global_position += _from * (0.1 - short)
		if _since_told > 4.0:
			_since_told = 0.0
			skin.ring(_player.global_position + Vector3.UP)
			cast.say("You can't get out at the other end", "There is nowhere to stand there.")
		return
	_was_outside = false
	_from = Vector3.ZERO
	_carry_over(_player, to, out)


## The stars fill the screen, and when they clear, they are there.
func _carry_over(player: Player, other: SpellDoor, out: Dictionary) -> void:
	skin.ring(player.global_position + Vector3.UP)
	skin.stretch(_stretched(ROOM))
	player.passing = true
	var its_id := other.get_instance_id()
	cast.hud.star_wipe(player.camera().unproject_position(player.global_position + Vector3.UP), func() -> void:
		player.arrive(out.at, out.by)
		player.passing = false
		if is_instance_id_valid(its_id):
			(instance_from_id(its_id) as SpellDoor).passed(out.at + Vector3.UP))


## Where they come out at the other end, and how far that turns them: {at, by}. It is
## straight on if they can stand there, or else as near to that as there is room.
func _somewhere_to_stand(going: Vector3) -> Dictionary:
	var ahead := turned(going)
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	var body := CapsuleShape3D.new()
	body.radius = WIDE - 0.04
	body.height = TALL - 0.1
	var space := get_world_3d().direct_space_state
	for off: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2.1, -2.1, 2.6, -2.6, PI]:
		var way := ahead.rotated(Vector3.UP, off)
		var middle := to.global_position
		var at := to.leave_by(middle, way, WIDE + 0.1)
		if Matter.current.ray(middle, at + way * WIDE, Matter.GROUND | Matter.BIG | Matter.BARRIER):
			continue
		var ground := Matter.current.ray(at, at + Vector3.DOWN * (DROP + to.half.y), Matter.GROUND | Matter.BIG)
		if ground.is_empty() or ground.normal.y < 0.7 or ground.position.y < _player.deepest(ground.position):
			continue
		var feet: Vector3 = ground.position + Vector3.UP * 0.02
		var room := PhysicsShapeQueryParameters3D.new()
		room.shape = body
		room.transform.origin = feet + Vector3.UP * (TALL / 2.0 + 0.06)
		room.collision_mask = Matter.GROUND | Matter.BIG | Matter.BARRIER
		if space.intersect_shape(room, 1).is_empty():
			return {at = feet, by = going.signed_angle_to(way, Vector3.UP)}
	return {}


# --- Water -------------------------------------------------------------------------------------

## Water runs in at the end that is under it. The water in the spell draws it uphill as well.
func _pour(delta: float) -> void:
	var foot := global_position + Vector3.DOWN * half.y * 0.9
	var level := Matter.current.water_top(global_position)
	var ground := Matter.current.ray(global_position, foot + Vector3.DOWN * 0.3, Matter.GROUND)
	var deep := Matter.current.water.depth_at(ground.position) if ground else 0.0
	if level < foot.y and deep > 0.004:
		level = ground.position.y + deep
	elif level < foot.y:
		return
	else:
		deep = INF
	var fall := level - to.global_position.y
	if fall < 0.0 and Matter.current.water_top(to.global_position) > to.global_position.y:
		# There is water at both ends, and the other is higher. It runs the other way.
		return
	var litres := POURS * ball.ball.much("water") * ball.power * delta * (1.0 if fall > 0.0 else 0.5)
	if deep < INF:
		litres = Matter.current.water.drink(ground.position, half.x + 0.3, litres)
	_poured += DROPS * delta
	var many := floori(_poured)
	_poured -= many
	if many == 0:
		# Nothing is lost: it waits for the next drop.
		_held += litres
		return
	litres += _held
	_held = 0.0
	var out := to.normal if to.normal and to.normal.y < 0.5 else to.turn * Vector3.FORWARD
	var fast := clampf(sqrt(2.0 * PageCast.WEIGHT * maxf(fall, 0.0)) * 0.35, 1.2, 5.0)
	for n in many:
		var off := Vector3(randf_range(-0.5, 0.5), randf_range(-0.6, 0.1), randf_range(-0.5, 0.5)) * to.half.y
		Matter.current.water.add_drop(to.leave_by(to.global_position + off, out, 0.02), out * fast * randf_range(0.8, 1.2) + Vector3.UP * randf_range(-0.2, 0.4), litres / many)


# --- The end of it --------------------------------------------------------------------------------

func leave() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	to = null
	skin.close()
	get_tree().create_timer(0.35).timeout.connect(queue_free)
