class_name Awake
extends Node3D
## Life in a thing that Wake was cast on. It hops after the detective, and does
## what it is for: a pail carries water to a fire, a besom sweeps, a lantern
## goes ahead and a quill writes in the air.

const STAYS := 60.0
const MOST := 4
## How far it will go to do its work.
const ERRAND := 14.0
## Further behind than this, it turns up at the detective's back.
const LOST := 18.0
## The highest it can hop up, and the deepest water it will stand in.
const STEP_UP := 1.05
const PADDLES := 0.12
## Where they walk, beside and behind the detective: right, and back.
const PLACES: Array[Vector2] = [Vector2(1.15, 0.7), Vector2(-1.15, 0.9), Vector2(0.55, 1.9), Vector2(-0.6, 2.1)]
## How each one moves. `face` is where its eyes are and `eyes` how wide they
## are; `leap` and `stride` are metres, `beat` seconds for a hop.
const USUAL := {way = "hop", stride = 0.55, leap = 0.2, beat = 0.34, words = "It follows you for a minute."}
const KINDS := {
	"pail": {stride = 0.8, leap = 0.3, beat = 0.42, face = Vector3(0, 0.165, -0.147), eyes = 0.17, words = "If it has water in it, it will put out any fire it sees."},
	"jug": {stride = 0.6, face = Vector3(-0.01, 0.12, -0.108), eyes = 0.13, words = "If it has water in it, it will put out any fire it sees."},
	"besom": {stride = 0.8, leap = 0.22, beat = 0.4, face = Vector3(0, 0.42, -0.06), eyes = 0.14, words = "It can't leave a dry leaf lying about."},
	"lantern": {stride = 0.7, leap = 0.22, face = Vector3(0, 0.15, -0.092), eyes = 0.13, words = "It goes ahead of you to light the way."},
	"candle": {stride = 0.5, face = Vector3(0, 0.07, -0.022), eyes = 0.06, words = "It goes ahead of you to light the way."},
	"chair": {way = "trot", stride = 0.5, leap = 0.09, beat = 0.2, face = Vector3(0, 0.8, 0.148), eyes = 0.24, words = "It trots after you on its own four legs."},
	"quill": {way = "fly", face = Vector3(0.008, 0.18, -0.012), eyes = 0.06, words = "Stand still, and it will write you a mark in the air."},
	"book": {stride = 0.45, leap = 0.16, beat = 0.3, face = Vector3(0, 0.024, -0.142), eyes = 0.1, words = "It hops after you like a toad."},
	"paper": {way = "fly", face = Vector3(0, 0.02, -0.02), eyes = 0.12, words = "It flutters round you like a moth."},
	"locket": {way = "fly", face = Vector3(0, 0.03, -0.014), eyes = 0.035, words = "It floats along beside you."},
	"thread": {way = "roll", stride = 0.7, leap = 0.04, beat = 0.36, face = Vector3(0, 0.03, -0.032), eyes = 0.05, words = "It rolls along and leaves a red line to follow back."},
}
const DUST := Color("cfc3a6")
## Seconds the red line stays behind a ball of thread.
const LINE_STAYS := 45.0
## Half the height of what a quill writes in the air, in metres.
const SLATE := 0.42

static var all: Array[Awake] = []

var thing: Thing
var player: Player
var spell: LastingSpell
## How much faster than usual it goes about.
var quick := 1.0
## The paper, which sticks to its back.
var sheet: Thing

var _kind: Dictionary
var _time := 0.0
var _eyes := MeshInstance3D.new()
var _eye_skin := ShaderMaterial.new()
var _next_blink := 1.2
var _gaze := Vector2.ZERO
var _look_at := Vector3.INF
var _happy := 0.0
var _facing := 0.0
var _turn_to := 0.0
## The hop it is in: from, to, and how far along it is. Below 0 it stands.
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _hop := -1.0
var _leap := 0.2
var _hurry := 1.0
var _rest := 0.0
var _beats := 0
## How squashed it is, as a spring.
var _squash := 0.0
var _squash_speed := 0.0
var _speed := Vector3.ZERO
## What it is doing: "pour", "fill" or "sweep", and seconds into it.
var _doing := ""
var _done := 0.0
var _heap := Vector3.ZERO
var _layer := 0
var _sheet_place := Transform3D.IDENTITY
## The line of a quill, and of a ball of thread.
var _trail: Trail3D
var _line: Trail3D
var _strokes: Array[PackedVector2Array] = []
var _stroke := 0
var _along := 0.0
var _slate := Transform3D.IDENTITY
var _still := 0.0


static func in_thing(which: Thing) -> bool:
	return all.any(func(other: Awake) -> bool: return other.thing == which)


func _ready() -> void:
	all.append(self)
	_kind = USUAL.merged(KINDS.get(thing.id, {}), true)
	_layer = thing.collision_layer
	# Nothing it bumps into, the detective included, is knocked over.
	thing.collision_layer = Matter.SMALL
	thing.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	thing.uproot()
	thing.freeze = true
	_from = thing.global_position
	_heap = _from
	var ahead := -thing.global_basis.z
	_facing = atan2(-ahead.x, -ahead.z)
	_turn_to = _facing
	_open_eyes()
	_stick_sheet()
	thing.skin.set_shader_parameter("awake", 1.0)
	if thing.id == "thread":
		_line = Shapes.line([Color("c8323a"), Color("c8323a"), Color("a02730")], 0.022, LINE_STAYS)
		_line.position = _from + Vector3.UP * 0.02
		_line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		get_parent().add_child(_line)
	get_parent().add_child(Shapes.gathering(thing.middle(), Color("dfeaff"), 18, 0.6, 0.4))
	spell.join(self)
	spell.ended.connect(_fall_asleep)


func _exit_tree() -> void:
	all.erase(self)


func _physics_process(delta: float) -> void:
	if Matter.current.paused or not is_instance_valid(spell):
		return
	if not is_instance_valid(thing) or not thing.is_inside_tree():
		go_to_sleep()
		return
	_time += delta
	thing.freeze = true
	_carry_sheet()
	_live(delta)
	_spring(delta)
	if _time < 1.0:
		_wake_up(delta)
		return
	if thing.stuck > 0.0 or thing.cold > Matter.STAYS_FROZEN - 12.0:
		# Held fast or frozen: all it can do is shake.
		_pose(_from, Vector3(0, 0, 0.05 * sin(_time * 42.0)))
		return
	_still = _still + delta if player.velocity.length() < 0.4 else 0.0
	if _doing:
		_work(delta)
	elif _kind.way == "fly":
		_fly(delta)
	else:
		_walk(delta)


# --- Waking and falling asleep -------------------------------------------------------

## It trembles, jumps up with its eyes open, and looks round for the detective.
func _wake_up(delta: float) -> void:
	if _time < 0.35:
		var shake := _time * 0.35
		_pose(_from, Vector3(sin(_time * 70.0), 0, cos(_time * 63.0)) * shake)
		return
	var t := (_time - 0.35) / 0.4
	if t - delta / 0.4 <= 0.0:
		_squash_speed = 7.0
		create_tween().tween_property(_eyes, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var way := player.global_position - _from
		_turn_to = atan2(-way.x, -way.z)
		get_parent().add_child(Shapes.sparks(thing.middle(), Color("dfeaff"), 12, 1.6, 0.6, 0.026, 1.0))
	_facing = lerp_angle(_facing, _turn_to, delta * 8.0)
	_pose(_from + Vector3.UP * 0.4 * maxf(4.0 * t * (1.0 - t), 0.0), Vector3.ZERO)
	if t >= 1.0 and t - delta / 0.4 < 1.0:
		_land()
		_happy = 0.9


func go_to_sleep() -> void:
	spell.part(self)
	if spell.count_pieces() > 0:
		_fall_asleep()


func _fall_asleep() -> void:
	if not all.has(self):
		return
	all.erase(self)
	set_physics_process(false)
	_end_line()
	if _line:
		_line.emitting = false
		get_tree().create_timer(LINE_STAYS).timeout.connect(_line.queue_free)
	var close := create_tween()
	close.tween_method(func(open: float) -> void: _eye_skin.set_shader_parameter("open", open), 1.0, 0.0, 0.25)
	if is_instance_valid(thing):
		thing.skin.set_shader_parameter("awake", 0.0)
		thing.collision_layer = _layer
		if thing.is_inside_tree():
			thing.freeze = thing.stuck > 0.0
			thing.linear_velocity = Vector3.ZERO
			thing.angular_velocity = Vector3.ZERO
			thing.sleeping = false
			close.parallel().tween_property(thing.look, "transform", Transform3D.IDENTITY, 0.2)
			get_parent().add_child(Shapes.smoke(thing.middle(), Color("dfeaff"), 5, 0.14, 0.5, 1.0))
	await get_tree().create_timer(0.5).timeout
	if is_instance_valid(_eyes):
		_eyes.queue_free()
	queue_free()


func _open_eyes() -> void:
	var box := thing.mesh.mesh.get_aabb()
	var wide: float = _kind.get("eyes", clampf(box.size.x * 0.8, 0.05, 0.2))
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, wide * 14.0 / 26.0)
	_eyes.mesh = quad
	_eye_skin.shader = load("res://magic/eyes.gdshader")
	_eyes.material_override = _eye_skin
	_eyes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eyes.position = _kind.get("face", Vector3(box.get_center().x, box.position.y + box.size.y * 0.55, box.position.z - 0.006))
	_eyes.rotation.y = PI
	_eyes.scale = Vector3.ONE * 0.01
	thing.look.add_child(_eyes)


## The paper goes to its back, where the detective sees it.
func _stick_sheet() -> void:
	if sheet == null:
		return
	var box := thing.mesh.mesh.get_aabb()
	var high := 0.7 if thing.id == "chair" else 0.45
	_sheet_place = Transform3D(Basis(Vector3.BACK, 0.12), Vector3(box.get_center().x, box.position.y + box.size.y * high, box.end.z + 0.012))
	sheet.look.scale = Vector3.ONE * clampf(box.size.length() * 0.9, 0.22, 1.0)
	sheet.collision_layer = 0


func _carry_sheet() -> void:
	if not is_instance_valid(sheet) or not sheet.spell_on:
		return
	var there := thing.look.global_transform.orthonormalized() * _sheet_place
	var share := clampf(_time / 0.5, 0.0, 1.0)
	sheet.global_transform = sheet.global_transform.orthonormalized().interpolate_with(there, share * share)


# --- Life in it ------------------------------------------------------------------------

## Blinking, looking about, and being frightened by fire.
func _live(delta: float) -> void:
	_next_blink -= delta
	if _next_blink < 0.0:
		_next_blink = randf_range(1.5, 4.5) if randf() > 0.25 else 0.22
	_happy -= delta
	var mood := 1 if _happy > 0.0 else 0
	if thing.burning >= 0.0 or thing.stuck > 0.0:
		mood = 2
	_eye_skin.set_shader_parameter("mood", mood)
	_eye_skin.set_shader_parameter("open", 0.05 if _next_blink < 0.11 else 1.0)
	var look := Vector2.ZERO
	if _look_at != Vector3.INF:
		var to := (thing.global_basis.orthonormalized().inverse() * (_look_at - _eyes.global_position)).normalized()
		look = Vector2(-to.x, to.y).limit_length(1.0)
	elif _time < 2.0:
		look.x = sin(_time * 6.0)
	_gaze = _gaze.lerp(look, delta * 7.0)
	_eye_skin.set_shader_parameter("gaze", _gaze)


func _spring(delta: float) -> void:
	_squash_speed += (-_squash * 260.0 - _squash_speed * 13.0) * delta
	_squash = clampf(_squash + _squash_speed * delta, -0.35, 0.35)


func _pose(at: Vector3, tilt: Vector3) -> void:
	thing.global_transform = Transform3D(Basis(Vector3.UP, _facing), at)
	var bulge := 1.0 - _squash * 0.55
	thing.look.transform = Transform3D(Basis.from_euler(tilt).scaled_local(Vector3(bulge, 1.0 + _squash, bulge)), Vector3.ZERO)


func _land() -> void:
	_from = _to if _hop >= 0.0 else _from
	_hop = -1.0
	_squash_speed = -3.2 if _kind.way != "trot" else -1.2
	if _kind.way != "trot":
		get_parent().add_child(Shapes.smoke(_from + Vector3.UP * 0.03, DUST, 3, 0.13, 0.25, 0.45, 1.4))


# --- Going about on the ground -----------------------------------------------------------

func _walk(delta: float) -> void:
	_facing = lerp_angle(_facing, _turn_to, minf(delta * 10.0, 1.0))
	if _hop < 0.0:
		_rest -= delta
		var sway := 0.035 * sin(_time * 3.0)
		_pose(_from, Vector3(0, 0, sway if thing.id == "besom" else 0.0))
		if _rest <= 0.0:
			_think()
		return
	_hop = minf(_hop + delta * _hurry * quick / _kind.beat, 1.0)
	var arc := 4.0 * _hop * (1.0 - _hop)
	var tilt := Vector3.ZERO
	match _kind.way:
		"trot":
			# First the front legs, then the back.
			tilt.x = 0.13 * sin(_hop * TAU) * (1.0 if _beats % 2 else -1.0)
			tilt.z = 0.06 * sin(_time * 14.0)
		"roll":
			tilt.x = -TAU * _hop
		_:
			tilt.x = -0.28 * sin(_hop * TAU)
			tilt.z = 0.08 * arc * (1.0 if _beats % 2 else -1.0)
	var at := _from.lerp(_to, _hop) + Vector3.UP * _leap * arc
	_pose(at, tilt)
	if _kind.way == "roll":
		# It turns about its middle, not its foot.
		thing.look.position = Vector3.UP * 0.03 - thing.look.basis * Vector3.UP * 0.03
		_line.global_position = at + Vector3.UP * 0.02
	if _hop >= 1.0:
		_land()
		_rest = 0.0 if _kind.way != "hop" else 0.05


## Decides what to do next, and takes one hop towards it.
func _think() -> void:
	_beats += 1
	if thing.burning >= 0.0:
		_run_about()
		return
	var job := _find_work()
	if job:
		_look_at = job.at
		var level := absf(job.at.y - _from.y) < 0.4
		if _flat(job.at - _from).length() < job.near and level:
			_doing = job.do
			_done = 0.0
			_heap = job.get("heap", _heap)
			_speed = job.at
			_turn_towards(job.at)
			return
		# If it is up on something, it hops up there too.
		_hop_towards(job.at, job.near * 0.8 if level else 0.25)
		return
	var goal := _place()
	var way := _flat(goal - _from)
	var from_them := _flat(player.global_position - _from).length()
	if from_them > LOST:
		_catch_up()
	elif way.length() > 0.75 and (player.velocity.length() > 0.4 or from_them > 2.6 or way.length() > 2.2):
		_look_at = Vector3.INF
		_hop_towards(goal, 0.2)
	else:
		_wait_about()


## Beside the detective, or in front of them if it has a light to show.
func _place() -> Vector3:
	var turn := player.model.global_basis.orthonormalized()
	if thing.facts.has("wick"):
		return player.global_position + turn * Vector3(-0.5, 0, -2.6)
	var spot := PLACES[maxi(all.find(self), 0) % PLACES.size()]
	return player.global_position + turn * Vector3(spot.x, 0, spot.y)


## Nothing to do: it watches the detective, and now and then hops for joy.
func _wait_about() -> void:
	_rest = randf_range(0.5, 1.1)
	_look_at = player.global_position + Vector3.UP * 1.5
	_turn_towards(_look_at)
	if randf() < 0.22:
		_happy = 0.8
		_to = _from
		_hop = 0.0
		_hurry = 1.0
		_leap = _kind.leap * 0.8
		_squash_speed = 2.0


func _turn_towards(at: Vector3) -> void:
	var way := _flat(at - _from)
	if way.length() > 0.1:
		_turn_to = atan2(-way.x, -way.z)


func _hop_towards(goal: Vector3, short_of: float) -> bool:
	var way := _flat(goal - _from)
	# The further it has to go, the longer and quicker its hops.
	_hurry = clampf(sqrt(way.length() / 1.6), 1.0, 1.9)
	if thing.burning >= 0.0:
		_hurry = maxf(_hurry, 1.6)
	var far := clampf(way.length() - short_of, 0.1, _kind.stride * _hurry)
	for aside: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
		var step := way.normalized().rotated(Vector3.UP, aside) * far
		var spot := _landing(step)
		if spot != Vector3.INF:
			_to = spot
			_hop = 0.0
			_leap = _kind.leap + maxf(spot.y - _from.y, 0.0) * 0.6
			_turn_to = atan2(-step.x, -step.z)
			_squash_speed = 2.6 if _kind.way == "hop" else 0.6
			return true
	_rest = 0.4
	return false


## Where a step would come down, or INF if it can't go there.
func _landing(step: Vector3) -> Vector3:
	var past: Array[RID] = [thing.get_rid()]
	var chest := _from + Vector3.UP * 0.3
	var wall := Matter.current.ray(chest, chest + step + step.normalized() * 0.2, Matter.GROUND | Matter.BARRIER, past)
	if wall and wall.normal.y < 0.5 and not Matter.current.ray(chest + Vector3.UP * STEP_UP * 0.75, chest + Vector3.UP * STEP_UP * 0.75 + step * 1.2, Matter.GROUND | Matter.BARRIER, past).is_empty():
		return Vector3.INF
	var above := _from + step + Vector3.UP * STEP_UP
	var under := Matter.current.ray(above, above + Vector3.DOWN * 5.0, Matter.GROUND | Matter.BIG, past)
	if under.is_empty() or under.normal.y < 0.6 or under.collider is Thing:
		return Vector3.INF
	var spot: Vector3 = under.position
	# No deeper than it is already, if it is standing in water.
	var deepest := maxf(0.4 if thing.burning >= 0.0 else PADDLES, Matter.current.water_top(_from) - _from.y)
	if Matter.current.water_top(spot) > spot.y + deepest:
		return Vector3.INF
	if _flat(spot - player.global_position).length() < 0.5:
		return Vector3.INF
	for other in all:
		if other != self and _flat(other._to - spot).length() < 0.4:
			return Vector3.INF
	return spot


## It has been left far behind, so it turns up again at the detective's back.
func _catch_up() -> void:
	var behind := player.global_position - player.facing() * 3.0
	var ground := Matter.current.ray(behind + Vector3.UP * 1.5, behind + Vector3.DOWN * 6.0, Matter.GROUND)
	if ground.is_empty() or Matter.current.water_top(ground.position) > ground.position.y + PADDLES:
		_rest = 1.0
		return
	Matter.current.puff(thing.middle(), Color("dfeaff"), 0.2)
	_from = ground.position
	_to = _from
	Matter.current.puff(_from + Vector3.UP * 0.2, Color("dfeaff"), 0.2)
	thing.global_position = _from
	thing.reset_physics_interpolation()


## On fire: it runs, to water if there is any.
func _run_about() -> void:
	var water := _nearest_water(ERRAND)
	if water != Vector3.INF:
		if Matter.current.water_top(_from) > _from.y:
			Matter.current.douse_near(_from, 0.4)
			return
		if _hop_towards(water, 0.0):
			return
	_hop_towards(_from + Vector3.FORWARD.rotated(Vector3.UP, _facing + randf_range(-1.6, 1.6)) * 2.0, 0.0)


# --- What each one is for ------------------------------------------------------------------

## Something to do close by: {at, near, do}, or empty.
func _find_work() -> Dictionary:
	if thing.facts.has("litres") and thing.frozen <= 0.0:
		return _find_water_work()
	if thing.id == "besom":
		return _find_litter()
	if thing.facts.has("wick") and not thing.lit and thing.damp <= 0.0:
		thing.light_up()
	return {}


func _find_water_work() -> Dictionary:
	var fire := _nearest_fire(ERRAND)
	if thing.litres > 0.4:
		if fire != Vector3.INF:
			return {at = fire, near = 0.95, do = "pour"}
		for dry in Matter.current.things:
			if dry.is_inside_tree() and dry.facts.has("soil") and dry.soil_water < 0.1 and dry.global_position.distance_to(_from) < 6.0:
				return {at = dry.global_position, near = 0.6, do = "pour"}
	if fire != Vector3.INF or thing.litres < float(thing.facts.litres) * 0.5:
		var water := _nearest_water(ERRAND)
		if water != Vector3.INF:
			return {at = water, near = 0.7, do = "fill"}
	return {}


func _find_litter() -> Dictionary:
	var best: Thing = null
	var least := 9.0
	for litter in Matter.current.things:
		if litter.id in SpellBook.TOO_SMALL and litter.is_inside_tree() and _flat(litter.global_position - _heap).length() > 1.0:
			var away := litter.global_position.distance_to(_from)
			if away < least:
				least = away
				best = litter
	if best == null:
		return {}
	# From the far side, so that it sweeps it home.
	var out := _flat(best.global_position - _heap).normalized()
	return {at = best.global_position + out * 0.35, near = 0.45, do = "sweep", heap = _heap}


func _nearest_fire(reach: float) -> Vector3:
	var best := Vector3.INF
	var least := reach
	for blaze in Matter.current.blazes:
		if blaze.is_burning() and blaze.global_position.distance_to(_from) < least:
			least = blaze.global_position.distance_to(_from)
			best = blaze.global_position
	for other in Matter.current.things:
		if other != thing and other.is_inside_tree() and other.burning >= 0.0 and other.global_position.distance_to(_from) < least:
			least = other.global_position.distance_to(_from)
			best = other.global_position
	return best


## The edge of the sea or the tarn, if it is close.
func _nearest_water(reach: float) -> Vector3:
	for far: float in [0.5, 1.5, 3.0, 5.0, 8.0, 11.0, 14.0]:
		if far > reach:
			break
		for n in 8:
			var spot := _from + Vector3.FORWARD.rotated(Vector3.UP, TAU * n / 8.0) * far
			var level := Matter.current.water_top(spot)
			if level > -100.0 and absf(level - _from.y) < 2.0:
				return Vector3(spot.x, level, spot.z)
	return Vector3.INF


## One job, from start to end. `_speed` holds where it is done.
func _work(delta: float) -> void:
	_done += delta
	_facing = lerp_angle(_facing, _turn_to, minf(delta * 12.0, 1.0))
	match _doing:
		"pour":
			# It rocks back, throws itself forward and tips the water out.
			var tip := 0.35 * smoothstep(0.0, 0.25, _done) - 1.95 * smoothstep(0.25, 0.5, _done) + 1.6 * smoothstep(1.15, 1.5, _done)
			_pose(_from + Vector3.UP * 0.22 * smoothstep(0.2, 0.5, _done) * (1.0 - smoothstep(1.15, 1.5, _done)), Vector3(tip, 0, 0))
			if _done > 0.45 and _done < 1.15 and thing.litres > 0.0:
				var amount := minf(4.0 * delta, thing.litres)
				thing.set_water(thing.litres - amount)
				thing.dribble += amount
				if thing.dribble >= Water.DROP_LITRES * 2.0:
					var lip := thing.look.global_transform * Vector3(0, thing.facts.drum.y, 0)
					Matter.current.water.pour(lip, _speed + Vector3(randf_range(-0.2, 0.2), 0.1, randf_range(-0.2, 0.2)), thing.dribble)
					thing.dribble = 0.0
			if _done > 1.5:
				_finish(0.6)
		"fill":
			_pose(_from, Vector3(-1.0 * sin(PI * clampf(_done / 0.7, 0.0, 1.0)), 0, 0))
			if _done > 0.35 and _done - delta <= 0.35:
				thing.set_water(thing.facts.litres)
				get_parent().add_child(Shapes.sparks(thing.middle() + (_speed - _from).normalized() * 0.3, Color("d8f2ff"), 20, 2.4, 0.6, 0.04, 8.0))
			if _done > 0.75:
				_finish(0.6)
		"sweep":
			var swing := sin(_done * 16.0)
			_pose(_from + _flat(_heap - _from).normalized() * 0.3 * _done, Vector3(-0.2, 0, 0.42 * swing))
			_turn_towards(_heap)
			Matter.current.blow(_speed, 0.75, _heap, 5.0)
			if fmod(_done, 0.2) < delta:
				get_parent().add_child(Shapes.smoke(_from + Vector3.UP * 0.06, DUST, 3, 0.18, 0.4, 0.5, 1.3))
			if _done > 0.6:
				_from = thing.global_position
				_finish(0.0)


func _finish(happy: float) -> void:
	_doing = ""
	_happy = happy
	_rest = 0.12
	_to = _from
	_squash_speed = -2.0


static func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0, way.z)


# --- The ones that fly ----------------------------------------------------------------------

func _fly(delta: float) -> void:
	if thing.id == "quill" and _still > 1.2:
		_write(delta)
		return
	_end_line()
	_strokes = []
	var turn := player.model.global_basis.orthonormalized()
	var spot := PLACES[maxi(all.find(self), 0) % PLACES.size()]
	var goal := player.global_position + turn * Vector3(spot.x * 0.75, 1.35, spot.y * 0.4)
	if thing.id == "paper":
		var round_them := _time * 1.4
		goal = player.global_position + Vector3(cos(round_them) * 1.2, 1.5 + 0.35 * sin(_time * 2.3), sin(round_them) * 1.2)
	if thing.burning >= 0.0:
		goal += Vector3(sin(_time * 13.0), 0.3 * sin(_time * 9.0), cos(_time * 11.0)) * 0.9
	_drift(goal, delta, 9.0)
	_look_at = Vector3.INF if player.velocity.length() > 0.4 else player.camera().global_position
	if _speed.length() > 0.5:
		_turn_to = atan2(-_speed.x, -_speed.z)
	elif _look_at != Vector3.INF:
		_turn_towards(_look_at)
	_facing = lerp_angle(_facing, _turn_to, delta * 6.0)
	if thing.id == "paper":
		# It claps its halves together, and rises as it does.
		var flap := absf(sin(_time * 9.0))
		_pose(_from + Vector3.UP * 0.05 * flap, Vector3(0.5, 0, 0.3 * sin(_time * 4.5)))
		thing.look.basis = thing.look.basis.scaled_local(Vector3(0.3 + 0.7 * flap, 1, 1))
	else:
		_pose(_from + Vector3.UP * 0.05 * sin(_time * 3.4), Vector3(-0.08 * _speed.length(), 0, 0.12 * sin(_time * 2.6)))


func _drift(goal: Vector3, delta: float, pull: float) -> void:
	_speed += ((goal - _from) * pull - _speed * 4.5) * delta
	_from += _speed.limit_length(9.0) * delta


## Writes one of the seven marks in the air, large and slow enough to copy.
func _write(delta: float) -> void:
	if _strokes.is_empty():
		MarkReader.load_marks()
		var spell_there: String = SpellBook.SPELLS.keys().pick_random()
		_strokes.assign(MarkReader.marks[spell_there])
		_stroke = 0
		_along = 0.0
		_trail = null
		var facing := Basis(Vector3.UP, player.camera().global_rotation.y)
		_slate = Transform3D(facing.scaled(Vector3.ONE * SLATE), player.global_position + facing * Vector3(0.75, 1.95, -1.9))
		thing.set_meta("mark", spell_there)
	_look_at = _from
	_facing = lerp_angle(_facing, player.camera().global_rotation.y + PI, delta * 6.0)
	if _stroke >= _strokes.size():
		# It admires its work, then starts another.
		_end_line()
		_along += delta
		_drift(_slate * Vector3(1.5, 0.4, 0), delta, 9.0)
		_happy = 0.3
		_pose(_from, Vector3(0, 0, 0.15 * sin(_time * 5.0)))
		if _along > 5.0:
			_strokes = []
		return
	var line := _strokes[_stroke]
	var start := _on_slate(line[0])
	if _trail == null:
		_drift(start, delta, 60.0)
		_speed *= 0.86
		_pose(_from, Vector3(0, 0, -0.5))
		if _from.distance_to(start) < 0.05:
			_from = start
			_along = 0.0
			var ink: Color = SpellBook.SPELLS[thing.get_meta("mark")].color
			_trail = Shapes.line([Color("ffffff"), ink, ink, ink], 0.045, 6.0)
			_trail.min_section_length = 0.012
			_trail.position = start
			_trail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			get_parent().add_child(_trail)
		return
	_along += delta * 1.3 / SLATE
	var left := _along
	var at := line[0]
	for n in range(1, line.size()):
		var part := line[n].distance_to(line[n - 1])
		if left < part:
			at = line[n - 1].lerp(line[n], left / part)
			left = -1.0
			break
		left -= part
		at = line[n]
	_from = _on_slate(at)
	_trail.global_position = _from
	_pose(_from, Vector3(0, 0, -0.5 + 0.12 * sin(_time * 21.0)))
	if left >= 0.0:
		_end_line()
		_stroke += 1
		_along = 0.0


func _on_slate(point: Vector2) -> Vector3:
	return _slate * Vector3(point.x, -point.y, 0)


## Lifts the nib. The line hangs there and fades.
func _end_line() -> void:
	if _trail == null:
		return
	var old := _trail
	_trail = null
	old.emitting = false
	get_tree().create_timer(6.5).timeout.connect(old.queue_free)
