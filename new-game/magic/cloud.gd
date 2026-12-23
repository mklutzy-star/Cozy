class_name Cloud
extends Node3D
## Something that hangs in the air for a while: a rain cloud, a storm, steam, snow, a whirl
## of sand or pollen. It stands over a place on the ground, the wind takes it along, and
## it does its one thing to whatever is under it or in it.

## What each counts as for the next element, by its name in elements.json. One that isn't in
## here is only seen, and nothing meets it.
const IS := {"rain cloud": "rain cloud", "storm cloud": "storm cloud", "steam": "steam", "snow cloud": "snow", "blizzard": "snow", "sandstorm": "sandstorm", "pollen": "pollen"}
## Those that are drawn as something else than their name.
const LOOKS := {"dust": "steam, steam as sand"}
const MOST := 12
## Which way the wind blows, as the trees of the island lean, and how fast it takes a cloud
## along, in metres a second. A gust adds this much of its own speed.
const WIND := Vector3(1, 0, 0)
const DRIFTS := 0.35
const BLOWN := 0.14
const FASTEST := 3.0
## Nobody sees who stands in one of these.
const HIDES: Array[String] = ["steam", "sandstorm", "blizzard"]
## How far a blizzard of the usual size reaches from its middle, in metres.
const STORM_IS_WIDE := 2.0
## Litres a second that rain brings, in so many drops.
const RAINS := 1.0
const DROPS := 14
## Rain puts out what burns under it, and wakes what grows, this often.
const SOAKS_EVERY := 1.0
## Seconds until a storm strikes first, and from then on, and how far round it finds iron.
const FIRST_STRIKE := 1.1
const STRIKES_EVERY := 2.0
const STRIKES_IN := 3.0
## Pollen looks round this often for what it touches.
const TOUCHES_EVERY := 0.25
## Metres a second of the wind in a whirl of sand. It takes light things round with it.
const WHIRLS := 6.0
## Seconds that pollen stays on what it stuck to, and that a cover of a line stays on things.
const STUCK_FOR := 60.0
## The dust that a whirl of sand leaves when it settles: how thick, and how far, in metres.
const DUST := 0.005
const DUST_REACH := 1.5
## How high over the ground rain begins, and lightning, where there is room for it.
const HANGS := 2.7

static var all: Array[Cloud] = []

var what := "steam"
var reach := 1.5
## How big it is drawn.
var big := 1.0
## Which way it goes, in metres a second.
var drift := Vector3.ZERO
var seconds := 20.0
var spell: LastingSpell
var caster: Player
var hud: Hud
## For the strikes of a storm: how many times stronger.
var hard := 0

var _shown: Flecks
## Which way it goes by itself. It comes back to that after a gust.
var _by_itself := Vector3.ZERO
var _going := false
var _age := 0.0
var _since := 0.0
var _next_drop := 0.0
var _next_strike := FIRST_STRIKE
## How far up rain begins.
var _top := HANGS
## It lights up as it strikes.
var _glow: Glow


## The cloud that a place is under, or in.
static func over(at: Vector3) -> Cloud:
	var nearest := INF
	var found: Cloud = null
	for cloud in all:
		var off := at - cloud.global_position
		var away := Vector2(off.x, off.z).length()
		if IS.has(cloud.what) and not cloud._going and away < cloud.reach and off.y > -1.0 and off.y < 4.0 and away < nearest:
			nearest = away
			found = cloud
	return found


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	all.append(self)
	if all.size() > MOST:
		all[0].finish()
	_by_itself = drift
	_shown = Flecks.lasting(LOOKS.get(what, what) as String, global_position, big, WIND)
	add_child(_shown)
	if what == "storm cloud":
		_glow = Glow.new(LineMarks.color("lightning"), 0.0, 7.0)
		_glow.position.y = 3.0
		add_child(_glow)
	_top = _high()
	Matter.current.blown.connect(_on_blown)
	if spell:
		spell.join(self)
		spell.ended.connect(finish)


func _exit_tree() -> void:
	all.erase(self)


## It thins out where it is, and is gone.
func finish() -> void:
	if _going:
		return
	_going = true
	all.erase(self)
	if is_instance_valid(spell):
		spell.part(self)
	if what == "sandstorm" and is_inside_tree():
		Cover.lay(global_position, "dust", DUST, DUST_REACH, 1.5, Cover.STAYS.dust)
	_shown.finish()
	_shown.tree_exited.connect(queue_free)


func _on_blown(centre: Vector3, near: float, wind: Vector3) -> void:
	var off := global_position - centre
	if _going or Vector2(off.x, off.z).length() > near + reach or absf(off.y) > 5.0:
		return
	# Straight up means that it blows outwards, all round.
	var way := Vector3(off.x, 0.0, off.z).normalized() * wind.length() if absf(wind.y) > absf(wind.x) + absf(wind.z) else Vector3(wind.x, 0.0, wind.z)
	drift = (drift + way * BLOWN).limit_length(FASTEST)


func _physics_process(delta: float) -> void:
	if Matter.current.paused or _going:
		return
	_age += delta
	if _age > seconds:
		finish()
		return
	_go_on(delta)
	_since += delta
	match what:
		"rain cloud":
			_rain(delta)
		"storm cloud":
			_storm(delta)
		"sandstorm":
			Matter.current.blow_round(global_position, reach, WHIRLS)
		"pollen":
			_stick()
		"steam":
			_open_letters()
		"blizzard":
			_snow_under()
	if HIDES.has(what) and caster and _is_in(caster.global_position):
		caster.veiled = 0.2


func _is_in(at: Vector3) -> bool:
	var off := at - global_position
	return Vector2(off.x, off.z).length() < reach and off.y > -1.0 and off.y < 2.5


## Goes with the wind, over the ground, and stops at walls.
func _go_on(delta: float) -> void:
	drift = drift.move_toward(_by_itself, delta * 0.4)
	if drift.length() < 0.01:
		return
	var from := global_position + Vector3.UP * 1.0
	var wall := Matter.current.ray(from, from + drift.normalized() * (reach * 0.6 + drift.length() * delta), Matter.GROUND)
	if wall and absf(wall.normal.y) < 0.5:
		drift = drift.slide(wall.normal) * 0.6
		return
	global_position += drift * delta
	var under := Matter.current.ray(global_position + Vector3.UP * 1.5, global_position + Vector3.DOWN * 6.0, Matter.GROUND)
	if under:
		global_position.y = move_toward(global_position.y, maxf(under.position.y, Matter.current.water_top(global_position)), 2.0 * delta)
	_shown.global_position = global_position


## How far up it hangs. Under a ceiling that is no higher than the ceiling.
func _high() -> float:
	var roof := Matter.current.ray(global_position + Vector3.UP * 0.4, global_position + Vector3.UP * (HANGS + 0.2), Matter.GROUND)
	return maxf(roof.position.y - global_position.y - 0.2, 0.5) if roof else HANGS


## It rains on the ground, which gets wet as it does from any drop. Every second it also
## puts out what burns there, and what grows there drinks.
func _rain(delta: float) -> void:
	_next_drop -= delta * DROPS
	while _next_drop < 0.0:
		_next_drop += 1.0
		var out := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * reach * 0.9
		Matter.current.water.add_drop(global_position + Vector3(out.x, _top, out.y), Vector3.DOWN * 7.0, RAINS * Cards.step_of(hard) / DROPS)
	if _since < SOAKS_EVERY:
		return
	_since = 0.0
	_top = _high()
	Matter.current.douse_near(global_position, reach * 0.9)
	var stalk := Beanstalk.at_spot(global_position)
	if stalk:
		stalk.drink(RAINS * Cards.step_of(hard) * 0.3)
	var lava := Mound.molten_at(global_position)
	if lava:
		lava.quench()


## Every two seconds it strikes the tallest iron under it, or else the ground. What the
## lightning meets there makes its mix with it, as lightning from a hand would.
func _storm(delta: float) -> void:
	if _glow:
		_glow.energy = move_toward(_glow.energy, 0.0, delta * 6.0)
	_next_strike -= delta
	if _next_strike > 0.0:
		return
	_next_strike = STRIKES_EVERY
	var iron := Acts.tallest_iron(global_position, STRIKES_IN, [])
	var spot := Acts.Spot.new()
	spot.world = get_parent()
	spot.caster = caster
	spot.hard = hard
	if iron:
		spot.put({position = Matter.current.at_top(iron), normal = Vector3.UP, collider = iron})
	else:
		var out := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * reach * 0.8
		var from := global_position + Vector3(out.x, _high(), out.y)
		var under := Matter.current.ray(from, from + Vector3.DOWN * 8.0, Matter.GROUND | Matter.BIG | Matter.SMALL)
		spot.put(under, global_position)
	add_child(Flecks.between("bolt", global_position + Vector3.UP * _high(), spot.at, 1.0 + 0.5 * hard))
	add_child(Flecks.burst("hit lightning", spot.at, Acts.BIG[hard] * 0.8, spot.normal))
	get_parent().add_child(Shapes.flash(spot.at + Vector3.UP * 0.5, LineMarks.color("lightning"), 3.0, 8.0, 0.35))
	if _glow:
		_glow.energy = 2.5
	Acts.land("lightning", spot, false)


## Pollen sticks to whatever is in it.
func _stick() -> void:
	if _since < TOUCHES_EVERY:
		return
	_since = 0.0
	for thing in Matter.current.things:
		if thing.is_inside_tree() and _is_in(thing.middle()):
			Stuck.on(thing, "gold", STUCK_FOR)
	if caster and _is_in(caster.global_position):
		Stuck.on(caster, "gold", STUCK_FOR)


## Steam opens the glue of a letter. There are no loose letters in the game yet, so for now
## it is anything of paper that gets damp.
func _open_letters() -> void:
	if _since < SOAKS_EVERY:
		return
	_since = 0.0
	for thing in Matter.current.things:
		if thing.is_inside_tree() and (thing.facts.tags as Array).has("paper") and _is_in(thing.middle()):
			thing.damp = maxf(thing.damp, 5.0)


## New snow falls into every print that somebody makes in the meantime.
func _snow_under() -> void:
	if _since < SOAKS_EVERY:
		return
	_since = 0.0
	for cover in Cover.all:
		if cover.what == "snow" and cover.global_position.distance_to(global_position) < cover.reach + reach:
			cover.refresh(cover.stays)
