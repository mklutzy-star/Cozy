class_name Afloat
extends Node3D
## A stone that a spell has raised, lifted all out of the ground so that it hangs a little
## above it. It bobs, and it can turn. Whoever stands on it goes along, and so does the iron
## that sticks to it. When its time is up it settles where it is.
##
## Cold makes it hover: then it counts as iron that hangs in the air, and the wind, a bolt or a
## vine takes it along over ground and water, with whoever rides on it.

## Seconds to come out of the ground, and to go back into it.
const UP_IN := 1.1
const DOWN_IN := 1.4
## How far it bobs, in metres, and seconds from one time to the next.
const BOBS := 0.02
const EVERY := 2.8
## How deep a stone stands in the ground, and how far its belly hangs below that.
const ROOTED := 0.3
const BELLY := 0.13
## How fast the wind behind it makes it and how fast it stops, in metres a second for each
## second. Nothing stands in its way that is no higher over the ground than this.
const SAILS := 4.5
const SLOWS := 3.0
const CLEARS := 0.3
## How fast it goes up and down with the ground under it.
const CLIMBS := 3.5
## On a string it comes along this much faster for each metre that it is behind, and no
## faster than this.
const COMES_ALONG := 3.0
const ON_A_STRING := 7.0
## Somebody who walks up to it hops on, if they are this near to its side and it is no higher
## over their feet than this.
const HOPS_ON := 0.55
const HOPS_UP := 1.75
## Over water deeper than this it sinks when its time is up.
const DEEP := 0.4

static var all: Array[Afloat] = []

var mound: Mound
## Metres from the ground to its belly.
var high := 0.12
var spell: LastingSpell
## What is seen to go on beneath it.
var under := ""
## Cold holds it up, and it can be ridden.
var hovers := false
## How far round it is turned, for whatever turns it.
var yaw := 0.0

var _foot := Vector3.ZERO
var _up := 0.0
var _age := 0.0
var _going := false
var _belly: MeshInstance3D
var _beneath: Flecks
## How it goes over the ground, the wind behind it, and for how many seconds yet.
var _speed := Vector3.ZERO
var _wind := Vector3.ZERO
var _blows_for := 0.0
var _trail: Flecks
var _tether: Tether
var _comes: Tween
## It goes to hang this high from now on.
var _high_now := 0.12


## What holds this stone up, or null if it stands on the ground.
static func on(stone: Mound) -> Afloat:
	for one in all:
		if one.mound == stone and not one._going:
			return one
	return null


## The one at this place that cold holds up, or null.
static func hovering_at(at: Vector3) -> Afloat:
	var stone := Mound.at_spot(at)
	var one := on(stone) if stone else null
	return one if one and one.hovers else null


## Lifts a stone out of the ground. One that hangs there already stays as long again.
static func raise(stone: Mound, spot: Acts.Spot, above: float, clock: LastingSpell) -> Afloat:
	var one := on(stone)
	if one:
		one.stay_by(clock)
		if spot.brings("ice"):
			one.hang_at(above)
			one.hover()
		return one
	one = Afloat.new()
	one.mound = stone
	one.high = above
	one.spell = clock
	one.under = "ripples" if spot.brings("water") else ""
	one.hovers = spot.brings("ice")
	one.position = stone.position
	spot.world.add_child(one)
	return one


func _ready() -> void:
	all.append(self)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_foot = mound.position
	_high_now = high
	yaw = mound.rotation.y
	spell.join(self)
	spell.ended.connect(finish)
	# It is gone again before long, so it is no place to be put back on.
	mound.set_meta("passing", true)
	# What grew on it held on to the ground.
	Growth.clear(_foot + Vector3.UP * mound.tall, mound.wide * 0.8)
	_belly = MeshInstance3D.new()
	_belly.mesh = _underside()
	_belly.material_override = mound.skin
	mound.add_child(_belly)
	add_child(Flecks.burst("dust", _foot + Vector3.UP * 0.05, clampf(mound.wide, 0.5, 1.5)))
	if under != "":
		_show_beneath(under, _foot + Vector3.UP * 0.03)
	elif hovers:
		hover()
	_comes = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_comes.tween_property(self, "_up", 1.0, UP_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _exit_tree() -> void:
	all.erase(self)
	if is_instance_valid(_tether):
		_tether.finish()


func _show_beneath(what: String, at: Vector3) -> void:
	if is_instance_valid(_beneath):
		_beneath.finish()
	_beneath = Flecks.lasting(what, at, clampf(mound.wide * 1.2, 0.5, 2.0))
	add_child(_beneath)


## How far it is out of the ground when it hangs.
func rises() -> float:
	return ROOTED + BELLY + _high_now


# --- What the next element makes of it ------------------------------------------------------

## From now on it is the cold that holds it up.
func hover() -> void:
	hovers = true
	_show_beneath("hovers", mound.global_position - Vector3.UP * (ROOTED + BELLY))


## It hangs there by another clock from now on.
func stay_by(clock: LastingSpell) -> void:
	clock.take_over(self, spell, finish)
	spell = clock


func hang_at(its_high: float) -> void:
	high = its_high


## The wind takes it this way for so many seconds.
func sail(wind: Vector3, seconds: float) -> void:
	_wind = wind
	_blows_for = seconds
	if not is_instance_valid(_trail):
		_trail = Flecks.lasting("fly air", mound.global_position, 1.5, wind)
		add_child(_trail)


## It flies off this way at once, for so many seconds.
func shoot(way: Vector3, seconds: float) -> void:
	_speed = Vector3(way.x, 0.0, way.z)
	_wind = _speed
	_blows_for = seconds
	if is_instance_valid(_tether):
		_tether.finish()
	if is_instance_valid(_trail):
		_trail.finish()
	_trail = Flecks.lasting("fly air, air as lightning", mound.global_position, 2.0, way)
	add_child(_trail)


## A vine from somebody's hand holds it, and it comes along.
func tie_to(someone: Player, long: float) -> void:
	_blows_for = 0.0
	if is_instance_valid(_tether):
		_tether.finish()
	_tether = Tether.new()
	_tether.someone = someone
	_tether.stone = mound
	_tether.long = long
	add_child(_tether)


# --- Every step -------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	# Split or sunk, there is nothing to hold up.
	if not is_instance_valid(mound) or not Mound.all.has(mound):
		_leave()
		return
	_age += delta
	_high_now = lerpf(_high_now, high, 1.0 - exp(-2.4 * delta))
	if not _going:
		_move_on(delta)
	var to := Transform3D(Basis(Vector3.UP, yaw), _foot + Vector3.UP * (rises() + BOBS * sin(_age * TAU / EVERY)) * _up)
	var by := to * mound.global_transform.affine_inverse()
	mound.carry(to)
	var magnet := MagnetStone.on(mound)
	if magnet:
		magnet.go_along(by)
	if hovers:
		if is_instance_valid(_beneath):
			_beneath.global_position = to.origin - Vector3.UP * (ROOTED + BELLY)
		if not _going:
			_let_on()


## Where the wind sends it, or a hand on a string leads it.
func _move_on(delta: float) -> void:
	if _blows_for > 0.0:
		_blows_for -= delta
		_speed = _speed.move_toward(_wind, SAILS * delta)
		if _blows_for <= 0.0:
			_trail.finish()
	elif is_instance_valid(_tether) and not _tether.is_over:
		_speed = _speed.move_toward((_tether.pull(_foot) * COMES_ALONG).limit_length(ON_A_STRING), 14.0 * delta)
	else:
		_speed = _speed.move_toward(Vector3.ZERO, SLOWS * delta)
	if _speed.length() < 0.02:
		return
	var its: Array[RID] = [mound.get_rid()]
	if mound.rider:
		its.append(mound.rider.get_rid())
	var way := _speed.normalized()
	var step := _speed * delta
	# It is as high in the air as it hangs now, and looks ahead of its own side.
	var level := mound.global_position + Vector3.UP * minf(CLEARS, mound.tall * 0.5)
	for side: float in [0.0, -0.7, 0.7]:
		var from := level + way.cross(Vector3.UP) * mound.wide * side
		var wall := Matter.current.ray(from, from + way * (mound.wide * (1.0 - absf(side) * 0.4) + 0.1) + step, Matter.GROUND, its)
		if wall and wall.normal.y < 0.6:
			# It goes along the wall from there, or stops.
			var out := Vector3(wall.normal.x, 0.0, wall.normal.z).normalized()
			if _speed.length() > 12.0:
				add_child(Flecks.burst("splits", wall.position, 1.0, wall.normal))
			_speed = _speed.slide(out) * 0.6
			_wind = _wind.slide(out)
			return
	_foot += step
	var below := Matter.current.ray(Vector3(_foot.x, level.y + 1.0, _foot.z), Vector3(_foot.x, level.y - 9.0, _foot.z), Matter.GROUND, its)
	var ground: float = maxf(below.position.y if below else _foot.y - 9.0, Matter.current.water_top(_foot))
	_foot.y = move_toward(_foot.y, ground, delta * (CLIMBS + _speed.length() * 0.5))
	if is_instance_valid(_trail) and _blows_for > 0.0:
		_trail.global_position = mound.global_position - way * mound.wide + Vector3.UP * 0.2
		_trail.going = _speed


## Whoever walks up to it hops on.
func _let_on() -> void:
	var someone := mound.rider
	if someone == null or not someone.is_on_floor() or someone.is_hopping() or someone.wish.length() < 0.5 or someone.aiming or someone.pointing:
		return
	var off := mound.global_position - someone.global_position
	var top := off.y + mound.tall
	var flat := Vector3(off.x, 0.0, off.z)
	if top > 0.12 and top < HOPS_UP and flat.length() < mound.wide + HOPS_ON and flat.normalized().dot(someone.wish.normalized()) > 0.6:
		someone.hop_to(mound.global_position + Vector3.UP * (mound.tall + 0.02) - flat.normalized() * mound.stands_within() * 0.4)


# --- How it ends -------------------------------------------------------------------------------

## It settles, and stands in the ground again.
func finish() -> void:
	if _going:
		return
	_end()
	_comes = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_comes.tween_property(self, "_up", 0.0, DOWN_IN).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_comes.tween_callback(_leave)


## It comes down this fast, and does this where it lands, as {at, wide}.
func slam(fast: float, lands: Callable) -> void:
	_end()
	if _comes:
		_comes.kill()
	var far := rises() * _up
	_comes = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	# Up a little first, as whoever swings a hammer does.
	_comes.tween_property(self, "_up", _up * 1.25, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_comes.tween_property(self, "_up", 0.0, maxf(far * 1.25 / fast, 0.04))
	_comes.tween_callback(func() -> void:
		lands.call(_foot)
		_leave())


func _end() -> void:
	_going = true
	hovers = false
	if is_instance_valid(spell):
		spell.part(self)
	# What has gone out by itself is freed, so it has no type any more.
	for shown: Variant in [_beneath, _trail]:
		if is_instance_valid(shown):
			(shown as Flecks).finish()
	if is_instance_valid(_tether):
		_tether.finish()


func _leave() -> void:
	if is_instance_valid(_belly):
		_belly.queue_free()
	if is_instance_valid(mound):
		mound.remove_meta("passing")
		var at := mound.global_position
		if Matter.current.water_top(at) - at.y > DEEP and not Ice.holds(at + Vector3.UP * 0.2):
			mound.sink()
	queue_free()


## The stone ends in a flat ring where it went into the ground. This closes it from below,
## as rough as a stone is that has never been dug out.
func _underside() -> ArrayMesh:
	var sides := 9 if mound.wide < 2.0 else 13 if mound.wide < 4.0 else 17
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var rings: Array[PackedVector3Array] = []
	for ring: Vector2 in [Vector2(1.0, 0.0), Vector2(0.62, 0.7)]:
		var points := PackedVector3Array()
		for n in sides:
			var out := mound.wide * ring.x * (1.0 + 0.07 * sin(n * 2.4)) * (1.0 if ring.y == 0.0 else 1.0 + 0.12 * sin(n * 4.1))
			points.append(Vector3(cos(TAU * n / sides) * out, -ROOTED - BELLY * ring.y * (1.0 + 0.3 * sin(n * 1.7)), sin(TAU * n / sides) * out))
		rings.append(points)
	var tip := Vector3(0.0, -ROOTED - BELLY, 0.0)
	for n in sides:
		var next := (n + 1) % sides
		for corner: Vector3 in [rings[0][n], rings[1][n], rings[0][next], rings[0][next], rings[1][n], rings[1][next], rings[1][n], tip, rings[1][next]]:
			tool.set_uv(Vector2(corner.x, corner.z))
			tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()
