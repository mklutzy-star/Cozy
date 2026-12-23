class_name Fighter
extends Node
## What the detective does with a weapon. A press of the button is a blow, and presses that
## follow one another make a string. Holding it down charges the strong one, which comes when
## it is let go. What each weapon can do is in Weapons, and Bearing moves the body.

enum {RESTS, STRIKES, CHARGES}

## Held for longer than this, in seconds, a press is not a tap any more.
const TAP := 0.18
## With less of a charge than this it is an ordinary blow after all.
const ENOUGH := 0.3
## They stay on guard for so many seconds after a blow, and after so many the string starts
## over.
const ALERT := 2.5
const FORGETS := 0.6
## On guard they stand. Faster than this, in m/s, they carry the weapon along.
const STROLL := 1.0
## How much of their speed is left while they rest, strike or charge.
const PACES: Array[float] = [1.0, 0.2, 0.5]
## How hard they brake for a blow, in m/s each second.
const BRAKES := 26.0
## A blow is worked out this many times in each frame, so that nothing slips through.
const STEPS := 4
const TURNS := 22.0
## How far down and up a blow can be aimed, in radians, and how much lower they go down with
## it, in metres. The tip stays this far off the ground.
const LOWEST := -0.8
const HIGHEST := 0.5
const CROUCH := 0.3
const CLEAR := 0.04
## They turn to what is this near to where they strike, in radians, and go so much further
## than usual to get to it, in metres.
const BESIDE := 0.7
const STRETCHES := 0.45
## How far a shot can be aimed, in metres. The crosshair is on a thing if it is this near to
## it, in radians.
const FAR := 120.0
const NEAR_IT := 0.03

var player: Player
var hud: Hud
## The weapon in their hands, or null.
var thing: Thing
var bearing: Bearing
var doing := RESTS

var _look: WeaponInHand
var _facts: Dictionary
var _shoots := false
var _carry: FightPose
var _guard: FightPose
var _ready_pose: FightPose
var _string: Array[FightMove] = []
var _charge: FightMove
var _reload: FightMove
## The blow they are at, how far into it they are, and which of the string comes next.
var _move: FightMove
var _time := 0.0
var _next := 0
## Where its wind-up ends: with the button held it waits there.
var _wound := 0.0
var _strength := 1.0
var _blow: Blow
## The pose that they come from, and how much of the way from it is done.
var _from := FightPose.new()
var _shown := FightPose.new()
var _blend := 1.0
var _blend_for := 0.1
var _pressed := false
var _pressed_for := 0.0
## They have pressed again before this blow was over.
var _wants := false
var _charged := 0.0
var _since := INF
var _alert := 0.0
var _on_guard := 0.0
## Seconds that everything stands still because the blow has hit something.
var _stop := 0.0
var _bounces := false
## Where they turn to, how far up they aim, and how far the blow carries them.
var _heading := 0.0
var _goal := 0.0
var _pitch := 0.0
var _tilt := 0.0
var _go := 0.0
var _hopped := false
var _clock := 0.0
## Where the model was in the frame before, and how the weapon really lay in the hand.
var _stood := Transform3D.IDENTITY
var _slip := Transform3D.IDENTITY
var _swoosh := Swoosh.new()


func _init(detective: Player, screen: Hud) -> void:
	player = detective
	hud = screen
	name = "Fighter"
	add_child(_swoosh)


func _ready() -> void:
	bearing = Bearing.new(player.model)


# --- The weapon in their hands ---------------------------------------------------------------

func take_up(weapon: Thing) -> void:
	thing = weapon
	_facts = Weapons.ALL[weapon.id]
	_shoots = Weapons.shoots(weapon.id)
	_carry = FightPose.new().read(_facts.carry as Dictionary)
	_guard = Weapons.resting(weapon.id)
	_ready_pose = Weapons.readied(weapon.id)
	_string.clear()
	for said: Dictionary in _facts.string:
		_string.append(FightMove.new(said.name as String, said, _guard))
	_charge = FightMove.new(_facts.charge.name as String, _facts.charge as Dictionary, _ready_pose)
	_reload = FightMove.new(_facts.reload.name as String, _facts.reload as Dictionary, _guard) if _facts.has("reload") else null
	weapon.lend_look(bearing.place)
	weapon.mesh.visible = false
	_look = WeaponInHand.new(weapon.id, weapon.skin)
	weapon.look.add_child(_look)
	if bearing.lefty != _facts.has("lefty"):
		bearing.armed = 0.0
	bearing.lefty = _facts.has("lefty")
	bearing.flips = _facts.has("flips")
	bearing.grasps.assign(_facts.get("grasps", [Basis.IDENTITY, Basis.IDENTITY]) as Array)
	_calm_down()
	_next = 0
	_alert = 0.0
	_on_guard = 0.0
	_shown = _carry.copy()
	_blend = 1.0


## The look of it goes back to the thing, which returns it to where it belongs.
func lay_down() -> void:
	if thing == null:
		return
	_calm_down()
	_look.queue_free()
	_look = null
	thing.mesh.visible = true
	thing = null


## What the button does with it.
func word() -> String:
	return "Shoot" if _shoots else "Attack"


func press() -> void:
	_pressed = true
	_pressed_for = 0.0
	if doing == RESTS:
		_strike()
	else:
		_wants = true


func let_go() -> void:
	_pressed = false
	if doing == CHARGES:
		_release()


## How much of a charge there is, from 0 to 1.
func charge() -> float:
	return clampf(_charged / (_facts.fills as float), 0.0, 1.0) if doing == CHARGES else 0.0


## Leaves off whatever they were at.
func _calm_down() -> void:
	_pressed = false
	_wants = false
	_stop = 0.0
	if doing != RESTS:
		_rest(0.2)


# --- Blows ---------------------------------------------------------------------------------

## The next blow of the string, or loading first if there is nothing left to shoot.
func _strike() -> void:
	_wants = false
	if _reload and thing.spent >= (thing.facts.holds as int):
		_play(_reload, 0.0, 0.12)
		return
	if _since > FORGETS:
		_next = 0
	var move := _string[_next]
	_next = (_next + 1) % _string.size()
	_play(move, 0.0, move.facts.get("blend", 0.1) as float)
	_wound = (move.facts.shoots as float) - 0.02 if _shoots else (move.facts.hits_from as float) * 0.9


## The button was let go: out comes the strong one, or the blow that this press began.
func _release() -> void:
	var share := charge()
	if share < ENOUGH:
		_play(_move, _wound, 0.06)
		return
	_next = 0
	_play(_charge, 0.0, 0.06)
	_strength = lerpf(0.6, 1.0, share)


func _play(move: FightMove, from: float, blend: float) -> void:
	if doing == RESTS:
		_heading = player.model.rotation.y
	_come_from(blend)
	doing = STRIKES
	_move = move
	_time = from
	_wound = 0.0
	_strength = 1.0
	_bounces = false
	_hopped = false
	_alert = ALERT
	_blow = null if _shoots else Blow.new(player, _facts, move.facts)
	var meant := _aim_at_something()
	if _blow:
		_blow.meant = meant


func _rest(blend: float) -> void:
	_come_from(blend)
	doing = RESTS
	_since = 0.0
	_bounces = false
	_pitch = 0.0


func _come_from(blend: float) -> void:
	_from = _shown.copy()
	_from.spin = wrapf(_from.spin, -180.0, 180.0)
	if thing.facts.has("holds"):
		# A sixth of a turn further on the cylinder looks the same.
		_from.works.z = 0.0
	_blend = 0.0
	_blend_for = blend


func _physics_process(delta: float) -> void:
	var at_hand := thing != null and player.seat.is_empty()
	bearing.armed = move_toward(bearing.armed, 1.0 if at_hand else 0.0, delta / 0.18)
	bearing.place.visible = at_hand
	if not at_hand or player.busy or hud.panel_open():
		_calm_down()
	_clock += delta
	if thing:
		_go_on(delta)
	else:
		bearing.braced = move_toward(bearing.braced, 0.0, delta / 0.15)
		bearing.bear(delta, 0.0)
	player.pace = PACES[doing]
	player.steered = doing != RESTS
	player.aiming = doing == CHARGES and _shoots
	hud.crosshair.charge = charge() if charge() > ENOUGH * 0.5 else 0.0


func _go_on(delta: float) -> void:
	var was := _time
	var tilt := _tilt
	var blend := _blend
	_since += delta
	_pressed_for += delta
	var still := _stop > 0.0
	_stop -= delta
	if not still:
		_blend = minf(_blend + delta / _blend_for, 1.0)
		match doing:
			RESTS:
				_stay_alert(delta)
			STRIKES:
				_strike_on(delta)
			CHARGES:
				_charged += delta
				_aim_at_something()
		_tilt = move_toward(_tilt, _pitch, delta * 8.0)
	_carry_forward(delta, was)
	if doing != RESTS:
		_heading = lerp_angle(_heading, _goal, 1.0 - exp(-delta * TURNS))
	_show(delta)
	var fills: float = _facts.fills
	if doing == CHARGES and not still and _charged >= fills and _charged - delta < fills:
		# It is as strong as it gets, and the tip of it says so.
		Matter.current.add_child(Flecks.burst("glint", bearing.place.global_transform * _tip()))
	if doing == STRIKES and not still and _time > was:
		_strike_through(delta, was, blend, tilt)
	_stood = player.model.global_transform


## On guard for a while after a blow, unless they walk off.
func _stay_alert(delta: float) -> void:
	_alert -= delta
	var on := _alert > 0.0 and Vector2(player.velocity.x, player.velocity.z).length() < STROLL
	_on_guard = move_toward(_on_guard, 1.0 if on else 0.0, delta / 0.25)


func _strike_on(delta: float) -> void:
	if _bounces:
		_time -= delta * 0.8
		if _time < _wound * 0.6:
			_next = 0
			_rest(0.25)
		return
	_time += delta
	_on_guard = 1.0
	if _pressed and not _wants and _wound > 0.0 and _time > _wound:
		# They wait there with it, and once it is no tap any more they charge.
		_time = _wound
		if _pressed_for > TAP:
			_come_from(0.2)
			doing = CHARGES
			_charged = 0.0
		return
	if _time < (_move.facts.next as float):
		return
	if _move == _reload:
		thing.spent = 0
		hud.refresh()
	if _wants:
		_since = 0.0
		_strike()
	elif _reload and _move != _reload and thing.spent >= (thing.facts.holds as int):
		_play(_reload, 0.0, 0.12)
	elif _time >= _move.long or _stick().length() > 0.3:
		_rest(0.22)


## Some blows carry them forward, or off the ground. For the others they stop.
func _carry_forward(delta: float, was: float) -> void:
	if doing != STRIKES:
		return
	var flat := Vector3(player.velocity.x, 0, player.velocity.z)
	var facts := _move.facts
	var gone := 0.0
	if facts.has("go") and _time > was:
		gone = smoothstep(facts.go_from as float, facts.go_to as float, _time) - smoothstep(facts.go_from as float, facts.go_to as float, was)
	if gone > 0.0:
		flat = Vector3(-sin(_goal), 0, -cos(_goal)) * gone * _go / delta
	elif flat.length() > Player.WALK_SPEED * PACES[STRIKES]:
		flat = flat.move_toward(Vector3.ZERO, BRAKES * delta)
	player.velocity = Vector3(flat.x, player.velocity.y, flat.z)
	if facts.has("hop") and not _hopped and _time >= (facts.go_from as float) and player.is_on_floor():
		_hopped = true
		player.velocity.y = facts.hop


func _stick() -> Vector2:
	return Vector2.ZERO if player.busy else Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")


# --- The body ------------------------------------------------------------------------------

func _pose_at(time: float, blend: float, tilt: float) -> FightPose:
	var pose: FightPose
	match doing:
		STRIKES:
			pose = _move.pose_at(time)
		CHARGES:
			pose = _ready_pose.copy()
			pose.at.y += sin(_clock * 2.2) * 0.004
			pose.body.y += sin(_clock * 2.2) * 0.5
		_:
			pose = _carry.copy()
			pose.mix(_guard, smoothstep(0.0, 1.0, _on_guard))
	if blend < 1.0:
		var mixed := _from.copy()
		mixed.mix(pose, smoothstep(0.0, 1.0, blend))
		pose = mixed
	_shown = pose
	return _aimed(pose, tilt) if tilt != 0.0 else pose


## A pose aimed higher or lower: as low as they mean to, or as the ground lets them.
func _aimed(pose: FightPose, tilt: float) -> FightPose:
	var aimed := _tipped(pose, tilt)
	if tilt > 0.0 or _shoots or _off_ground(aimed):
		return aimed
	var fits := 0.0
	var step := 0.5
	for tries in 6:
		if _off_ground(_tipped(pose, tilt * (fits + step))):
			fits += step
		step *= 0.5
	return _tipped(pose, tilt * fits)


func _tipped(pose: FightPose, tilt: float) -> FightPose:
	var tipped := pose.copy()
	if tilt < 0.0 and not _shoots:
		tipped.crouch(CROUCH * tilt / LOWEST)
	tipped.raise(tilt)
	return tipped


func _off_ground(pose: FightPose) -> bool:
	return (_handle(pose) * Vector3(0, (_facts.blade as Vector2).y, 0)).y > CLEAR


func _show(delta: float) -> void:
	var pose := _pose_at(_time, _blend, _tilt)
	if doing != RESTS:
		player.model.rotation.y = _heading + deg_to_rad(pose.spin)
	var braced := 1.0 if doing != RESTS else _on_guard
	bearing.braced = move_toward(bearing.braced, braced, delta / 0.12)
	bearing.aloft = player.model.flies or _hopped and not player.is_on_floor()
	bearing.gaze = _tilt * 0.6
	bearing.pose = pose
	_look.guide(pose)
	bearing.bear(delta, player.model.arm(0 if bearing.lefty else 1).rotation.x * 0.35 * (1.0 - bearing.braced))
	_look.work(pose.works, bearing.other_hand())


## The end of the weapon that does the work, seen from where it is held.
func _tip() -> Vector3:
	return _facts.shot.from if _shoots else Vector3(0, (_facts.blade as Vector2).y, 0)


## Where the weapon is in a pose, seen from the model.
func _handle(pose: FightPose) -> Transform3D:
	return Transform3D(Basis(pose.turn), pose.at) * Transform3D(Basis.IDENTITY, -pose.by)


# --- What a blow does ------------------------------------------------------------------------

## Goes through this frame's part of the blow in small steps: what the blade meets on its
## way, and the streak that it leaves.
func _strike_through(delta: float, was: float, blend: float, tilt: float) -> void:
	var facts := _move.facts
	if facts.has("shoots") and was < (facts.shoots as float) and _time >= (facts.shoots as float):
		_shoot(facts.strength as float * _strength)
	if facts.has("ejects") and was < (facts.ejects as float) and _time >= (facts.ejects as float):
		Matter.current.add_child(Flecks.burst("cases", _look.global_transform * Vector3(0, 0.05, -0.06), 1.0, Vector3.UP, player.facing()))
	var now := player.model.global_transform
	var slip := _handle(_pose_at(_time, _blend, _tilt)).affine_inverse() * now.affine_inverse() * bearing.place.global_transform
	if facts.has("hits_from") and _time > (facts.hits_from as float) and was < (facts.hits_to as float):
		var blade: Vector2 = facts.get("blade", _facts.blade)
		if was <= (facts.hits_from as float):
			_swoosh.begin(blade.y - blade.x, _move == _charge)
			_blow.strength = _strength
		for n in range(1, STEPS + 1):
			var share := n / float(STEPS)
			var pose := _pose_at(lerpf(was, _time, share), lerpf(blend, _blend, share), lerpf(tilt, _tilt, share))
			var weapon := _stood.interpolate_with(now, share) * _handle(pose) * _slip.interpolate_with(slip, share)
			var inner := weapon * Vector3(0, blade.x, 0)
			var tip := weapon * Vector3(0, blade.y, 0)
			var age := delta * (1.0 - share)
			if facts.has("thrust"):
				_swoosh.add_thrust(tip, player.camera().global_position, age)
			else:
				_swoosh.add(inner, tip, age)
			var met := _blow.pass_through(weapon.origin, inner, tip)
			if met != Blow.NOTHING:
				_feel(met)
			if met == Blow.STOPPED:
				_bounces = true
				break
	if facts.has("slams") and was < (facts.slams as float) and _time >= (facts.slams as float):
		_blow.slam(bearing.place.global_transform * _tip())
		_feel(Blow.STRUCK)
	_slip = slip


## Everything stands still for a moment when a blow lands, and longer for a heavy one.
func _feel(met: int) -> void:
	var stops: float = _facts.stops * (1.6 if _move == _charge else 1.0)
	_stop = maxf(_stop, stops * (0.7 if met == Blow.STOPPED else 1.0))
	player.arm().shake(stops * (0.55 if _move.facts.has("slams") else 0.35))


## Looses an arrow or a bolt, or fires.
func _shoot(strength: float) -> void:
	var weapon := bearing.place.global_transform
	var shot: Dictionary = _facts.shot
	var from := weapon * (shot.from as Vector3)
	# With the end of it in a wall, it begins on this side of the wall.
	var chest := player.global_position + Vector3.UP * 1.2
	var wall := Matter.current.ray(chest, from, Matter.GROUND)
	if wall:
		from = wall.position + (wall.normal as Vector3) * 0.05
	Shot.loose(shot, from, _mark(), strength)
	if thing.facts.has("holds"):
		thing.spent += 1
		hud.refresh()
		Matter.current.add_child(Flecks.burst("muzzle", from, 1.0, Vector3.UP, from.direction_to(_mark())))
		player.arm().shake(0.035)


# --- Aiming ----------------------------------------------------------------------------------

func _shoulders() -> Vector3:
	return player.global_position + Vector3.UP * 1.17


## Where they turn to, how high they aim, and how far they have to go. Gives what they mean
## to hit, as _nearest does.
func _aim_at_something() -> Dictionary:
	if _move == _reload:
		_goal = _heading
		_pitch = 0.0
		return {}
	if _shoots:
		var to := _mark() - _shoulders()
		var away := Vector2(to.x, to.z).length()
		_goal = atan2(-to.x, -to.z) if away > 1.2 else player.looks_to()
		_pitch = clampf(atan2(to.y, away), LOWEST, HIGHEST)
		_go = _move.facts.get("go", 0.0)
		return {}
	var stick := _stick()
	_goal = player.looks_to()
	if stick.length() > 0.3 and doing != CHARGES:
		var way := player.way_of(stick)
		_goal = atan2(-way.x, -way.z)
	_go = _move.facts.get("go", 0.0)
	_pitch = 0.0
	if doing == CHARGES:
		return {}
	var blade: Vector2 = _move.facts.get("blade", _facts.blade)
	var reach := blade.y + 0.5
	var found := _nearest(reach + _go + STRETCHES)
	var low := 0.0
	if found:
		var to: Vector3 = found.middle - _shoulders()
		var away := Vector2(to.x, to.z).length()
		_goal = atan2(-to.x, -to.z)
		_go = clampf(away - (found.girth as float) - reach * 0.75, 0.0, _go + STRETCHES)
		low = _angle_to(to.y, maxf(away - _go, 0.3))
	else:
		var seen := Aim.from(player)
		if seen.hit and seen.away(seen.point) < reach + 0.4 and seen.hit.normal.y < 0.5:
			low = _angle_to(seen.point.y - _shoulders().y, maxf(seen.away(seen.point), 0.3))
	_pitch = 0.0 if _move.facts.has("slams") else clampf(low, LOWEST, HIGHEST)
	return found


## How far up they have to aim, or down, at what is so much higher and so far away.
func _angle_to(up: float, away: float) -> float:
	var angle := atan2(up, away)
	if angle < 0.0:
		# With bent knees it is not so far down any more.
		angle = minf(atan2(up + CROUCH * minf(angle / LOWEST, 1.0), away), 0.0)
	return angle


## What they strike at, for as far as they get: what the crosshair is on, or else the nearest
## in the way that they turn to. What it is, its middle, and how far that is from its side.
## Empty if there is nothing.
func _nearest(reach: float) -> Dictionary:
	var all: Array[Dictionary] = []
	for one in Matter.current.things:
		if one.is_inside_tree() and one.mass > 0.05:
			all.append({what = one, middle = one.middle(), girth = one.girth(), big = one.half_size()})
	for piece in Furnishings.in_reach(_shoulders(), reach + 0.5):
		var size := piece.box.size
		all.append({what = piece, middle = piece.place * piece.box.get_center(), girth = minf(size.x, size.z) / 2.0, big = size.length() / 2.0})
	var aim := Aim.from(player)
	var best := {}
	var least := INF
	for one in all:
		var to: Vector3 = one.middle - _shoulders()
		var away := Vector2(to.x, to.z).length() - (one.girth as float)
		var aside := absf(angle_difference(_goal, atan2(-to.x, -to.z)))
		if away > reach or to.y > 1.0 or to.y < -1.6 or aside > BESIDE:
			continue
		var seen: Vector3 = one.middle - aim.eye
		var off := seen.angle_to(aim.way)
		var score := off - 1.0 if off < NEAR_IT + atan((one.big as float) * 0.6 / seen.length()) else away + aside * 2.0
		if score < least and Matter.current.ray(_shoulders(), one.middle as Vector3, Matter.GROUND).is_empty():
			least = score
			best = one
	return best


## Where a shot goes: exactly where the crosshair is. A quick one beside something small is
## meant for that.
func _mark() -> Vector3:
	var aim := Aim.from(player)
	var from := aim.eye + aim.way * maxf((_shoulders() - aim.eye).dot(aim.way), 0.0)
	var to := aim.eye + aim.way * FAR
	var seen := Matter.current.ray(from, to, Matter.GROUND | Matter.SMALL | Matter.BIG)
	var small := Furnishings.first_met(from, seen.position as Vector3 if seen else to, 0.01)
	if small:
		return small.at
	if doing != CHARGES and _move != _charge and not (seen and seen.collider is Thing):
		var found := aim.pick(Aim.FAR, func(one: Thing) -> bool: return one.mass > 0.05, NEAR_IT)
		if found:
			return found.middle()
	return seen.position if seen else to
