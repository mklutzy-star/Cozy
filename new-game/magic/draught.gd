class_name Draught
extends Left
## Steam that fire has made so hot that it shoots straight up. Whoever steps into it goes up
## with it as far as the roofs, and hangs at the top for as long as it blows. Beside it their
## coat holds them, so they come down softly. Loose things go up as well, the light ones
## highest. See docs/research/leftovers.md.

## How high it goes for each metre a second that it blows, and how far below its top it
## grows weak, in metres.
const GOES_UP := 0.9
const FADES := 1.6
## Nothing heavier than this goes up in it, in kilos. The heaviest hangs so much lower.
const LIFTS := 60.0
const LOWER := 0.45
## Metres of it that one effect shows, and seconds until the next one above it begins.
const SHOWS := 3.3
const THEN := 0.22
## What is in it dries, and what is frozen round it thaws, looked at this often.
const DRIES_EVERY := 0.5

var speed := 9.0
## How high it goes here. A ceiling ends it.
var top := 8.0
var lasts := 6.0

var _shown: Array[Flecks] = []
var _age := 0.0
var _since := 0.0


static func shoot_up(spot: Acts.Spot, with: Dictionary) -> bool:
	var ground := spot.below(4.0)
	if ground.is_empty():
		return false
	var draught := Draught.new()
	draught.what = "hot draught"
	draught.speed = with.speed
	draught.reach = maxf(with.reach, 0.5)
	draught.lasts = spot.lasts(with)
	draught.caster = spot.caster
	draught.position = ground.position
	draught.top = (with.speed as float) * GOES_UP
	var roof := Matter.current.ray(draught.position + Vector3.UP * 0.4, draught.position + Vector3.UP * draught.top, Matter.GROUND)
	if roof:
		draught.top = maxf((roof.position as Vector3).y - draught.position.y - 0.2, 0.6)
	draught.high = draught.top
	draught.spell = spot.after_line(draught.lasts)
	spot.world.add_child(draught)
	return true


func most() -> int:
	return 3


func _begin() -> void:
	Matter.current.blown.emit(global_position, reach + 0.6, Vector3.UP * speed)
	var foot := Flecks.lasting("draught's foot", global_position, clampf(reach / 0.8, 0.75, 1.75))
	add_child(foot)
	_shown.append(foot)
	for n in maxi(ceili(top / SHOWS), 1):
		_show_from(n * SHOWS, n * THEN)


func _show_from(up: float, wait: float) -> void:
	if wait > 0.0:
		await get_tree().create_timer(wait, false).timeout
	if is_over or not is_inside_tree():
		return
	var part := Flecks.lasting("draught", global_position + Vector3.UP * up, clampf(reach / 0.8, 0.75, 1.75))
	add_child(part)
	_shown.append(part)


func _physics_process(delta: float) -> void:
	if Matter.current.paused or is_over:
		return
	_age += delta
	_since += delta
	if _since > DRIES_EVERY:
		_since = 0.0
		Matter.current.warm(global_position, reach + 0.8, DRIES_EVERY)
	for thing in Matter.current.things:
		if thing.is_inside_tree() and not thing.facts.has("rooted") and thing.mass < LIFTS and _is_in(thing.middle(), thing.half_size() * 0.5):
			_carry(thing, delta)
	if caster and is_instance_valid(caster) and _is_in(caster.global_position, 0.15):
		if caster.stalk:
			caster.let_go()
		var up := _blows_at(caster.global_position.y - global_position.y, top - 0.4)
		if up > 0.0:
			caster.lift(up)
		caster.gliding = true


## Metres a second that it blows this high up, for something that hangs at `level` in it.
func _blows_at(high_up: float, level: float) -> float:
	return speed * clampf((level - high_up) / FADES, 0.0, 1.0) + 0.25 * sin(_age * 3.0)


func _carry(thing: Thing, delta: float) -> void:
	thing.freeze = false
	thing.sleeping = false
	thing.damp = maxf(thing.damp - delta * 4.0, minf(thing.damp, 0.01))
	var level := top * (1.0 - LOWER * thing.mass / LIFTS) - 0.4
	var off := global_position - thing.global_position
	var up := _blows_at(thing.global_position.y - global_position.y, level)
	thing.linear_velocity = thing.linear_velocity.move_toward(Vector3(off.x * 2.0 - off.z, up, off.z * 2.0 + off.x), 26.0 * delta)
	thing.angular_velocity = thing.angular_velocity.move_toward(Vector3(0.5, 1.8, 0.4), 6.0 * delta)


func _is_in(at: Vector3, more: float) -> bool:
	var off := at - global_position
	return Vector2(off.x, off.z).length() < reach + more and off.y > -0.4 and off.y < top + 0.6


func _end() -> void:
	for part in _shown:
		part.finish()
	create_tween().tween_callback(queue_free).set_delay(1.2)
