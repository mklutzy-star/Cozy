class_name LitIce
extends Left
## Ice that has shut lightning in. It shines like a lamp for as long as it is ice, and when
## it melts the lightning runs through the water again.

## The lamp hangs so high over it, in metres.
const LAMP := 0.9
const COLOR := Color("a48cff")
## Seconds that the lightning still runs through the water once it is out.
const RUNS_ON := 10.0
const LOOKS_EVERY := 0.3
## It shows at this many places at the most, and they are lit from the middle outwards, so
## many metres a second.
const MOST_SHOWN := 5
const RUNS := 5.0
const APART := 1.5
## Of the places that were ice so many can be water before it is out.
const HOLDS_ON := 0.5

var big := 1.0
## Every place where there is ice with lightning in it.
var places := PackedVector3Array()

var _shown: Array[Flecks] = []
var _since := 0.0
var _glow: Glow


## The lightning that runs through the water there stays in it, now that it is ice. False
## if there is no ice.
static func keep(spot: Acts.Spot) -> bool:
	var water := Matter.current.water
	var live := LiveWater.at_spot(spot.at)
	var those := water.ice_near(spot.at, maxf(spot.reach, 0.6) + 0.4)
	if those.is_empty() and Ice.holds(spot.at):
		those.append(spot.at)
	if those.is_empty():
		return false
	if live:
		live.finish()
	var there := Left.at_spot(spot.at, "lit ice")
	if there:
		there.finish()
	var made := LitIce.new()
	made.what = "lit ice"
	made.places = those
	made.big = spot.big_of("glows in ice")
	made.reach = maxf(spot.reach, 0.6)
	made.high = 1.0
	made.caster = spot.caster
	made.position = spot.at
	spot.world.add_child(made)
	return true


func tags() -> Array:
	return ["ice", "frozen", "charged"]


## Lamps like this one light up what is this far off.
func shine(far: float) -> void:
	if _glow == null:
		_glow = Glow.new(COLOR, 0.0, far)
		_glow.flickers = true
		_glow.position.y = LAMP
		add_child(_glow)
	_glow.reach = far
	create_tween().tween_property(_glow, "energy", 1.5, 0.5)


func _begin() -> void:
	var those := PackedVector3Array([global_position])
	for place in places:
		var is_near := false
		for other in those:
			is_near = is_near or place.distance_to(other) < APART
		if not is_near and those.size() < MOST_SHOWN:
			those.append(place)
	for place in those:
		_show_at(place, place.distance_to(global_position) / RUNS)


func _show_at(at: Vector3, wait: float) -> void:
	if wait > 0.0:
		await get_tree().create_timer(wait, false).timeout
	if is_over:
		return
	var shown := Flecks.lasting("glows in ice", at + Vector3.UP * 0.02, big if at.is_equal_approx(global_position) else maxf(big * 0.6, 0.5))
	add_child(shown)
	_shown.append(shown)


func _physics_process(delta: float) -> void:
	if Matter.current.paused or is_over:
		return
	_since += delta
	if _since < LOOKS_EVERY:
		return
	_since = 0.0
	var still := 0
	for place in places:
		if Matter.current.water.is_frozen(place) or Ice.holds(place):
			still += 1
	if still < places.size() * HOLDS_ON:
		_let_go()


## The ice has melted: what was shut in runs through the water.
func _let_go() -> void:
	var spot := Acts.Spot.new()
	spot.world = get_parent()
	spot.caster = caster
	spot.put({position = global_position})
	finish()
	Matter.current.add_child(Flecks.burst("hit lightning", global_position, 0.75))
	LiveWater.make(spot, reach, RUNS_ON, 1.0)


func _end() -> void:
	for shown in _shown:
		shown.finish()
	if _glow:
		create_tween().tween_property(_glow, "energy", 0.0, 0.4)
	create_tween().tween_callback(queue_free).set_delay(1.2)
