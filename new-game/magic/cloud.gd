class_name Cloud
extends Node3D
## Something that hangs in the air for a while: a rain cloud, a storm, steam, snow, a whirl
## of sand or pollen. It stands over a place on the ground, the wind takes it along, and
## it does its one thing to whatever is under it or in it. A "downpour" is what comes down when
## a cloud has gone into something else: it only rains, and nothing meets it.

## What each counts as for the next element, by its name in elements.json. One that isn't in
## here is only seen, and nothing meets it.
const IS := {"rain cloud": "rain cloud", "storm cloud": "storm cloud", "steam": "steam", "snow cloud": "snow", "blizzard": "snow", "sandstorm": "sandstorm", "pollen": "pollen"}
## Those that are drawn as something else than their name.
const LOOKS := {"dust": "steam, steam as sand"}
## What is seen of each at its usual size: how far out from its middle, and from how high to
## how high over the ground, in metres. Whoever aims at that means the cloud.
const BODY := {
	"rain cloud": [1.3, 2.4, 3.7], "storm cloud": [1.6, 2.5, 3.9], "snow cloud": [1.5, 2.5, 3.7],
	"steam": [0.9, 0.0, 2.3], "sandstorm": [1.3, 0.0, 2.5], "pollen": [0.9, 0.3, 1.7], "blizzard": [2.0, 0.0, 2.3],
}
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
## Litres a second that rain brings, in so many drops. When it pours there are more of them.
const RAINS := 1.0
const DROPS := 14.0
const POURS := 70.0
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
## Mushrooms come up in a ring: so far from the middle, and at so many places on it.
const RING := 2.3
const PLACES := 8
## No strike comes nearer to the detective than this, in metres.
const CLEAR := 1.1
## Seconds from one flash inside a whirl of sand to the next.
const FLASHES_EVERY := 0.8
## It remembers so many places where it has been, each this far from the one before.
const REMEMBERS := 4
const APART := 2.4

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
## An effect that it looks like, if that isn't the one of its name.
var looks := ""
## Litres a second that fall out of it, and what is in them: see Water. Below 0 it is as much
## as a rain cloud brings.
var rains := -1.0
var tint := Vector2.ZERO
## Called with the place under it, every time that it has soaked what is there, and when it
## has rained itself out.
var soaks := Callable()
var ends := Callable()
## What each strike of it brings: an element, or a mix by its name. Without it that is
## plain lightning.
var strikes_then := ""
## It flashes inside for so many seconds, and strikes all iron this near, this often.
var flashes_for := 0.0
var flashes_in := 1.5
var flashes_every := 1.5
## Where it has been, the last of them last.
var been: Array[Vector3] = []

var _shown: Flecks
## Which way it goes by itself. It comes back to that after a gust.
var _by_itself := Vector3.ZERO
var _going := false
var _age := 0.0
var _since := 0.0
var _next_drop := 0.0
var _next_strike := FIRST_STRIKE
var _next_flash := 0.0
var _strikes := 0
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


## The first cloud that a straight way goes into, and where: {cloud, at}. Empty if there is
## none. One that the way begins in is not in the way.
static func in_the_way(from: Vector3, to: Vector3) -> Dictionary:
	var found := {}
	var nearest := INF
	for cloud in all:
		var along := cloud._goes_in(from, to)
		if along < nearest:
			nearest = along
			found = {cloud = cloud, at = from.lerp(to, along)}
	return found


## The rain of a cloud that has just gone into something else, over a place. Null if none is.
static func pouring_on(at: Vector3) -> Cloud:
	for cloud in all:
		if cloud.what == "downpour" and not cloud._going and Vector2(at.x - cloud.global_position.x, at.z - cloud.global_position.z).length() < cloud.reach:
			return cloud
	return null


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	all.append(self)
	if all.size() > MOST:
		all[0].finish()
	_by_itself = drift
	been.append(global_position)
	var seen := looks if looks else LOOKS.get(what, what) as String
	if FleckRecipes.of(seen):
		_shown = Flecks.lasting(seen, global_position, big, WIND)
		add_child(_shown)
	if what == "downpour":
		# What is under it is wet as soon as the first drops are down.
		_since = SOAKS_EVERY * 0.6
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


## It thins out where it is, and is gone. One that is used up has gone into something else, and
## leaves nothing of its own.
func finish(is_used_up := false) -> void:
	if _going:
		return
	_going = true
	all.erase(self)
	if is_instance_valid(spell):
		spell.part(self)
	if what == "sandstorm" and is_inside_tree() and not is_used_up:
		Cover.lay(global_position, "dust", DUST, DUST_REACH, 1.5, Cover.STAYS.dust)
	if ends.is_valid() and is_inside_tree():
		ends.call(under())
	if _shown == null:
		queue_free()
		return
	_shown.finish()
	_shown.tree_exited.connect(queue_free)


## It is there for at least so many seconds yet.
func stay(for_seconds: float) -> void:
	seconds = maxf(seconds, _age + for_seconds)
	if is_instance_valid(spell):
		spell.lasts = maxf(spell.lasts, for_seconds)
		spell.renew(for_seconds)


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
		"rain cloud", "downpour":
			_rain(delta)
		"storm cloud":
			_storm(delta)
		"sandstorm":
			Matter.current.blow_round(global_position, reach, WHIRLS)
			if flashes_for > 0.0:
				_flash_inside(delta)
		"pollen":
			_stick()
		"steam":
			_open_letters()
		"blizzard":
			_snow_under()
	if HIDES.has(what) and caster and _is_in(caster.global_position):
		caster.veiled = 0.2


## How far along a straight way it goes into what is seen of this cloud, from 0 to 1. INF if it
## doesn't, or begins in there.
func _goes_in(from: Vector3, to: Vector3) -> float:
	if _going or not BODY.has(what):
		return INF
	var body: Array = BODY[what]
	var at := from - global_position
	var way := to - from
	var first := -INF
	var last := INF
	# Between its lowest and its highest,
	if absf(way.y) < 0.001:
		if at.y < (body[1] as float) * big or at.y > (body[2] as float) * big:
			return INF
	else:
		var low := ((body[1] as float) * big - at.y) / way.y
		var high := ((body[2] as float) * big - at.y) / way.y
		first = minf(low, high)
		last = maxf(low, high)
	# and no further out than it reaches.
	var level := Vector2(way.x, way.z)
	var beside := Vector2(at.x, at.z)
	var over_it := beside.length_squared() - pow((body[0] as float) * big, 2.0)
	if level.length() < 0.001:
		if over_it > 0.0:
			return INF
	else:
		var half := beside.dot(level)
		var root := half * half - level.length_squared() * over_it
		if root < 0.0:
			return INF
		first = maxf(first, (-half - sqrt(root)) / level.length_squared())
		last = minf(last, (-half + sqrt(root)) / level.length_squared())
	return first if first > 0.0 and first < 1.0 and first < last else INF


## Whether a place in the air is in what is seen of it.
func holds(at: Vector3) -> bool:
	if _going or not BODY.has(what):
		return false
	var body: Array = BODY[what]
	var off := (at - global_position) / big
	return Vector2(off.x, off.z).length() < (body[0] as float) and off.y > (body[1] as float) and off.y < (body[2] as float)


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
	var ground := Matter.current.ray(global_position + Vector3.UP * 1.5, global_position + Vector3.DOWN * 6.0, Matter.GROUND)
	if ground:
		global_position.y = move_toward(global_position.y, maxf(ground.position.y, Matter.current.water_top(global_position)), 2.0 * delta)
	if _shown:
		_shown.global_position = global_position
	if been[-1].distance_to(global_position) > APART:
		been.append(global_position)
		if been.size() > REMEMBERS:
			been.pop_front()


## The place on the ground under it.
func under() -> Acts.Spot:
	var spot := Acts.Spot.new()
	spot.world = get_parent()
	spot.caster = caster
	spot.hud = hud
	spot.hard = hard
	spot.reach = reach
	return spot.put(Matter.current.ray(global_position + Vector3.UP * 1.2, global_position + Vector3.DOWN * 2.5, Matter.GROUND), global_position)


## What something lands on that goes into it up there: the place under it, and where that was.
func met_at(up: Vector3) -> Dictionary:
	return under().hit.merged({up = up})


## How far up it hangs. Under a ceiling that is no higher than the ceiling.
func _high() -> float:
	var roof := Matter.current.ray(global_position + Vector3.UP * 0.4, global_position + Vector3.UP * (HANGS + 0.2), Matter.GROUND)
	return maxf(roof.position.y - global_position.y - 0.2, 0.5) if roof else HANGS


## It rains on the ground, which gets wet as it does from any drop. Every second it also
## puts out what burns there, and what grows there drinks. Of petals nothing gets wet.
func _rain(delta: float) -> void:
	var litres := rains if rains >= 0.0 else RAINS * Cards.step_of(hard)
	var drops := clampf(DROPS * sqrt(litres / RAINS), DROPS, POURS)
	_next_drop -= delta * drops if litres > 0.0 else 0.0
	while _next_drop < 0.0:
		_next_drop += 1.0
		var out := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * reach * 0.9
		Matter.current.water.add_drop(global_position + Vector3(out.x, _top, out.y), Vector3.DOWN * 7.0, litres / drops, tint)
	if _since < SOAKS_EVERY:
		return
	_since = 0.0
	_top = _high()
	if litres > 0.0:
		_soak(litres)
	if soaks.is_valid():
		soaks.call(under())


func _soak(litres: float) -> void:
	Matter.current.douse_near(global_position, reach * 0.9)
	var stalk := Beanstalk.at_spot(global_position)
	if stalk:
		stalk.drink(litres * 0.3)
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
	_strikes += 1
	var spot := under()
	spot.reach = Cards.REACH
	spot.put(_what_it_strikes(), global_position)
	var is_fire := strikes_then == "fire"
	var from := global_position + Vector3.UP * _high()
	add_child(Flecks.between("bolt, lightning as fire" if is_fire else "bolt", from, spot.at, 1.0 + 0.5 * hard))
	get_parent().add_child(Shapes.flash(spot.at + Vector3.UP * 0.5, LineMarks.color("fire" if is_fire else "lightning"), 3.0, 8.0, 0.35))
	if _glow:
		_glow.energy = 2.5
	if strikes_then == "":
		add_child(Flecks.burst("hit lightning", spot.at, Acts.BIG[hard] * 0.8, spot.normal))
		Acts.land("lightning", spot, false)
		return
	if is_fire:
		add_child(Flecks.burst("hit fire", spot.at, Acts.BIG[hard] * 1.25, spot.normal))
	Acts.then(strikes_then, spot)


## Lightning takes the tallest iron near there, and fire the tallest thing under it. Mushrooms
## come up all round it, one place after the other. Whatever finds nothing goes into the ground.
func _what_it_strikes() -> Dictionary:
	var out := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * reach * 0.8
	match strikes_then:
		"Mushrooms":
			out = _next_in_the_ring()
		"fire":
			var tallest := _tallest_thing()
			if tallest:
				return {position = Matter.current.at_top(tallest), normal = Vector3.UP, collider = tallest}
		_:
			var iron := Acts.tallest_iron(global_position, STRIKES_IN, [])
			if iron:
				return {position = Matter.current.at_top(iron), normal = Vector3.UP, collider = iron}
	var from := global_position + Vector3(out.x, _high(), out.y)
	return Matter.current.ray(from, from + Vector3.DOWN * 8.0, Matter.GROUND | (0 if strikes_then == "Mushrooms" else Matter.BIG | Matter.SMALL))


## The next place on the ring, or the one after it where the detective stands in the way.
func _next_in_the_ring() -> Vector2:
	for n in PLACES:
		var out := Vector2.from_angle(TAU * (_strikes + n) / PLACES) * RING
		var at := global_position + Vector3(out.x, 0.0, out.y)
		if caster == null or Vector2(at.x - caster.global_position.x, at.z - caster.global_position.z).length() > CLEAR:
			_strikes += n
			return out
	return Vector2.ZERO


## Whatever stands highest under it and doesn't burn yet. Null if nothing does.
func _tallest_thing() -> Thing:
	var best: Thing = null
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or thing.lit or thing.burning >= 0.0 or not _is_in(thing.middle()):
			continue
		if best == null or Matter.current.at_top(thing).y > Matter.current.at_top(best).y:
			best = thing
	return best


## Lightning in the sand: it runs round the outside of the whirl, where it can be seen, and now
## and then it goes to all the iron in it.
func _flash_inside(delta: float) -> void:
	flashes_for -= delta
	_next_flash -= delta
	_next_strike -= delta
	if _next_flash <= 0.0:
		_next_flash = FLASHES_EVERY * randf_range(0.6, 1.2)
		var turn := _faces() + randf_range(-0.9, 0.9)
		var goes_round := randf_range(0.7, 1.3) * (1.0 if randf() > 0.5 else -1.0)
		var high := randf_range(1.5, 2.3)
		var from := _on_its_side(turn - goes_round * 0.5, high)
		var to := _on_its_side(turn + goes_round * 0.5, high - randf_range(0.5, 1.4))
		add_child(Flecks.between("bolt", from, to, 1.0))
		add_child(Flecks.burst("hit lightning", to, 0.4))
		get_parent().add_child(Shapes.flash((from + to) * 0.5, LineMarks.color("lightning"), 2.6, 7.0, 0.25))
	if _next_strike <= 0.0:
		_next_strike = flashes_every
		var place := under()
		for iron in SkyActs.iron_round(global_position, flashes_in + 0.3):
			SkyActs.jump_to(place, _on_its_side(_faces() + randf_range(-0.5, 0.5), 2.0), iron, 1.0)


## Which side of it is seen, as a turn round its middle.
func _faces() -> float:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return randf() * TAU
	return atan2(eye.global_position.z - global_position.z, eye.global_position.x - global_position.x)


## A place on the outside of a whirl, which is wider the higher up it is.
func _on_its_side(turn: float, high: float) -> Vector3:
	return global_position + (Vector3(cos(turn), 0.0, sin(turn)) * lerpf(0.75, 1.35, high / 2.4) + Vector3.UP * high) * big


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
