class_name Bog
extends Left
## Mud with so much water in it that it bears nothing any more. Whatever lies in it goes down
## bit by bit, and is held there. Somebody who stands in it sinks no further than half their
## own weight in mud, as in real quicksand, and gets on slowly. When the mud is dry, baked or
## gone, everything comes up again. See docs/research/leftovers.md.

## How fast things go down, and how fast the detective does, in metres a second.
const SWALLOWS := 0.13
const SINKS := 0.2
const COMES_OUT := 0.9
## The detective goes no deeper than this, and walks with this much of their speed.
const TO_THE_KNEES := 0.46
const WADES := 0.3
## A thing is held once it has lain as still as this for so many seconds.
const STILL := 0.5
const LIES_FOR := 0.3
## How deep the mud is that is seen of it, in metres.
const THICK := 0.022
## Seconds until everything is up again, and how high it jumps out, in metres a second.
const UP_IN := 0.35
const POPS := 2.6
const LOOKS_EVERY := 0.5

## How far down it goes, in metres, and which way the ground there looks.
var deep := 0.6
var lies_on := Vector3.UP

## How long each thing has lain still in it so far.
var _lies: Dictionary[Thing, float] = {}
## How far each thing in it has gone down, and where it lay at first.
var _down: Dictionary[Thing, float] = {}
var _lay: Dictionary[Thing, Vector3] = {}
## How far down the detective is.
var _sunk := 0.0
var _bubbles: Flecks
var _since := 0.0


## Opens one where mud lies. False if none does.
static func open(spot: Acts.Spot, with: Dictionary) -> bool:
	var ground := spot.below(3.0)
	if ground.is_empty() or spot.is_open_water():
		return false
	var there := Left.at_spot(ground.position, "bog") as Bog
	if there:
		there.deep = maxf(there.deep, with.deep as float)
		return true
	var bog := Bog.new()
	bog.what = "bog"
	bog.deep = with.deep
	bog.reach = maxf(spot.reach, 0.6) + 0.55
	bog.high = 0.6
	bog.caster = spot.caster
	bog.position = ground.position
	bog.lies_on = ground.normal
	spot.world.add_child(bog)
	return true


## How far down somebody is at a place, in metres. 0 where there is no bog.
static func depth_at(at: Vector3) -> float:
	var bog := Left.at_spot(at, "bog") as Bog
	return bog._sunk if bog else 0.0


func most() -> int:
	return 4


## It is only where the mud is.
func holds(at: Vector3) -> bool:
	return super(at) and Matter.current.water.is_mud(at)


func _begin() -> void:
	await get_tree().create_timer(Acts.WATER_LANDS, false).timeout
	if is_over or not is_inside_tree():
		return
	Matter.current.water.fill_in(global_position, reach, THICK, Vector2(0.0, 0.5))
	_bubbles = Flecks.lasting("bog", global_position + Vector3.UP * (THICK + 0.012), reach / 1.4)
	add_child(_bubbles)
	_bubbles.turn(Quaternion(Vector3.UP, lies_on))


func _physics_process(delta: float) -> void:
	if Matter.current.paused or is_over:
		return
	_since += delta
	if _since > LOOKS_EVERY + Acts.WATER_LANDS:
		_since = Acts.WATER_LANDS
		if Matter.current.water.lies_near(global_position, reach).y < Acts.ENOUGH or Matter.current.water.is_hard_mud(global_position):
			finish()
			return
	for thing in Matter.current.things:
		# What has stuck in the mud before is loose now.
		if _down.has(thing) or not thing.is_inside_tree() or (thing.freeze and thing.stuck <= 0.0) or thing.facts.has("rooted"):
			continue
		# At the top of a jump it is still as well, but not for long.
		if thing.linear_velocity.length() > STILL or not holds(thing.global_position):
			_lies.erase(thing)
			continue
		_lies[thing] = _lies.get(thing, 0.0) + delta
		if _lies[thing] > LIES_FOR:
			_lies.erase(thing)
			_down[thing] = 0.0
			_lay[thing] = thing.global_position
			thing.stuck = 0.0
			thing.freeze = true
	_forget_what_is_gone()
	for thing in _down:
		_swallow(thing, delta)
	var stands := caster != null and caster.is_on_floor() and holds(caster.global_position)
	_sunk = move_toward(_sunk, TO_THE_KNEES if stands else 0.0, (SINKS if stands else COMES_OUT) * delta)


## Somebody has pulled it out, or it isn't there at all any more.
func _forget_what_is_gone() -> void:
	for those: Dictionary in [_down, _lay, _lies]:
		for it: Variant in those.keys():
			if not is_instance_valid(it) or not (it as Thing).is_inside_tree() or (those != _lies and not (it as Thing).freeze):
				those.erase(it)


## A little further down, the heavy side first, until only its top looks out.
func _swallow(thing: Thing, delta: float) -> void:
	var tall := thing.mesh.mesh.get_aabb().size.y
	var goes_to := minf(maxf(tall - 0.05, 0.04), deep)
	if _down[thing] >= goes_to:
		return
	_down[thing] = minf(_down[thing] + SWALLOWS * delta, goes_to)
	thing.global_position = _lay[thing] + Vector3.DOWN * _down[thing]
	thing.rotate(global_basis.x, delta * 0.12 * (1.0 if thing.get_index() % 2 == 0 else -1.0))


## The ground is firm again and pushes everything up.
func _end() -> void:
	if _bubbles:
		_bubbles.finish()
	_forget_what_is_gone()
	for thing in _down:
		_give_back(thing)
	get_tree().create_timer(UP_IN * 2.0, false).timeout.connect(queue_free)


func _give_back(thing: Thing) -> void:
	var up := thing.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	up.tween_property(thing, "global_position", _lay[thing] + Vector3.UP * 0.04, UP_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	up.tween_callback(func() -> void:
		thing.freeze = false
		thing.sleeping = false
		thing.linear_velocity = Vector3.UP * POPS)
	add_child(Flecks.burst("clods", _lay[thing], 0.4))


func _exit_tree() -> void:
	super()
	if not is_over:
		_forget_what_is_gone()
		for thing in _down:
			thing.freeze = false
