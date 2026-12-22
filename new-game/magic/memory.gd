class_name Memory
extends Aura
## Light and dark together show who was here. In a house that is whoever uses what stands
## there, one after another, with what they do and when. Anywhere else it is the detective,
## who walks by again. A thing shows where it was picked up.

## It goes on for at least this long, so that there is time to see somebody pass.
const LASTS := 14.0
## Seconds that each of those who live here is shown.
const EACH := 6.0
## How near somebody has to have passed, and how many seconds ago at most.
const NEAR := 2.2
const AGO := 100.0
## Where it goes along with the detective, only what is older than this counts, and it looks
## for somebody this often.
const OLD := 20.0
const LOOKS := 1.0
## The most people at once, and how many of the detective.
const MOST := 12
const SELVES := 3
## The most of those who have crossed a beam.
const CROSSED := 5
const NUMBERS: Array[String] = ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Eleven", "Twelve", "Many"]

## What it was cast at, if that was a thing.
var thing: Thing

var _echoes: Array[Echo] = []
var _visits: Array[Furnishings.Visit] = []
var _shown := 0
var _since := 0.0
var _said := false
var _has_looked := false


func _ready() -> void:
	super()
	var light := Shine.new()
	light.is_memory = true
	light.beside(self)
	cast.world.add_child(light)


func _measure() -> void:
	reach = maxf(ball.strength("memory", size, power), wide)
	if carrier is SpellBall:
		thing = (carrier as SpellBall).stuck_in as Thing
	_has_looked = false


## True where it goes round the detective, or flies.
func _goes_along() -> bool:
	return carrier is SpellBall and (carrier as SpellBall).goes()


func _go(delta: float) -> void:
	_echoes = _echoes.filter(func(echo: Variant) -> bool: return is_instance_valid(echo))
	for echo in _echoes:
		echo.clear = grown
	if _is_leaving:
		return
	if not _has_looked and grown >= 1.0:
		# By now a ball that floats has come to its place.
		_has_looked = true
		_since = 0.0
		_clear()
		if is_instance_valid(thing):
			_ask(thing)
		elif not carrier is SpellLaser and not _goes_along():
			_look_round()
	_since += delta
	if carrier is SpellLaser and _since > Touch.EVERY:
		_since = 0.0
		_see_who_crossed()
	elif _visits.size() > 1 and _since > EACH:
		_since = 0.0
		_shown = (_shown + 1) % _visits.size()
		_show_visit()
	elif _goes_along() and _echoes.is_empty() and _since > LOOKS:
		_since = 0.0
		_show_self(1, OLD)


func leave() -> void:
	super()
	_clear()


## Everybody it has shown so far goes.
func _clear() -> void:
	for echo: Variant in _echoes:
		if is_instance_valid(echo):
			echo.leave()
	_visits.clear()
	_shown = 0


func _add(echo: Echo) -> void:
	_echoes.append(echo)
	cast.world.add_child(echo)


func _say(title: String, more: String) -> void:
	_said = true
	cast.say(title, more)


# --- Who was here --------------------------------------------------------------------------

## With Area it shows all who were in the room at once, and otherwise one after another.
func _look_round() -> void:
	if wide > 0.0:
		var those := Furnishings.gathering(global_position, reach)
		for visit: Furnishings.Visit in those.slice(0, MOST):
			_add(Echo.of_somebody(visit.place(), visit.in_a_skirt(), visit.tall()))
		if those.size() > 1:
			_tell_all(those)
		elif those:
			_tell(those[0])
	else:
		_visits = Furnishings.visits(global_position, reach)
		if _visits:
			_show_visit()
	_show_self(SELVES if wide > 0.0 else 1, 0.0)
	if _echoes.is_empty():
		_show_nobody()


func _show_visit() -> void:
	var visit := _visits[_shown]
	for echo in _echoes:
		if echo.has_meta("visit"):
			echo.leave()
	var echo := Echo.of_somebody(visit.place(), visit.in_a_skirt(), visit.tall())
	echo.set_meta("visit", true)
	_add(echo)
	_tell(visit)


func _tell(visit: Furnishings.Visit) -> void:
	_say(visit.title, "Here at %s, to %s." % [visit.time(), visit.doing])


## What most of them were here for, and since when.
func _tell_all(those: Array[Furnishings.Visit]) -> void:
	var times: Dictionary[String, int] = {}
	for visit in those:
		times[visit.doing] = times.get(visit.doing, 0) + 1
	var most: String = times.keys().reduce(func(a: String, b: String) -> String: return b if times[b] > times[a] else a)
	var first := those.filter(func(visit: Furnishings.Visit) -> bool: return visit.doing == most)
	_say("%s people were here" % NUMBERS[mini(those.size(), NUMBERS.size() - 1)], "At %s, to %s." % [(first[0] as Furnishings.Visit).time(), most])


## The detective, as often as they have been here. Strength looks further back, and begins
## with what is longest ago.
func _show_self(most: int, least_ago: float) -> void:
	for steps in PastSteps.all:
		var those: Array = Array(steps.passes(global_position, maxf(NEAR, wide))).filter(func(moment: int) -> bool:
			var ago := steps.seconds_ago(moment)
			return ago > least_ago and ago < AGO * power)
		if power > 1.0:
			those.reverse()
		for moment: int in those.slice(0, most):
			_add(Echo.of_walk(steps, moment, most == 1))
		if those and not _said:
			var ago := steps.seconds_ago(those[0])
			_say("The ground remembers you", "You passed here %s ago." % ("%d seconds" % ago if ago < 90 else "%d minutes" % roundi(ago / 60.0)))


## Somebody from so long ago that nobody knows who it was.
func _show_nobody() -> void:
	var ground := Matter.current.ray(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 4.0, Matter.GROUND)
	var at: Vector3 = ground.position if ground else cast.player.global_position + cast.player.facing() * 2.0
	var way := cast.player.global_position - at
	_add(Echo.of_somebody({pose = "stand", at = at, facing = atan2(-way.x, -way.z), high = 0.0}, false))
	_say("Somebody stood here once", "They have no face. It was too long ago.")


## A thing shows where it was, and who took it. A seat shows who sat on it.
func _ask(what: Thing) -> void:
	if what.facts.has("seat") and what.global_basis.y.y > 0.8:
		_add(Echo.of_somebody({pose = "sit", at = what.global_position, facing = what.global_rotation.y, high = 0.47}, true))
		_say("Somebody sat here", "They have no face. It was too long ago.")
		return
	_add(Echo.of_thing(what))
	if not Echo.has_moved(what):
		_say("The %s remembers" % (what.facts.name as String).to_lower(), "Nobody has moved it.")
		return
	_say("The %s remembers" % (what.facts.name as String).to_lower(), what.story)
	for steps in PastSteps.all:
		var moment := steps.find(what.came_from, NEAR)
		if moment >= 0:
			_add(Echo.of_moment(steps, moment))


# --- Along a beam --------------------------------------------------------------------------

## Everybody who ever crossed this line stands where they crossed it.
func _see_who_crossed() -> void:
	var beam: SpellLaser = carrier
	if not is_instance_valid(beam):
		return
	var near_end := beam.start()
	var far_end := beam.end()
	var wanted: Dictionary[String, bool] = {}
	for steps in PastSteps.all:
		for moment in steps.crossings(near_end, far_end).slice(0, CROSSED):
			if steps.seconds_ago(moment) > AGO * power:
				continue
			var key := "%d %d" % [steps.get_instance_id(), moment]
			wanted[key] = true
			if not _echoes.any(func(echo: Echo) -> bool: return echo.get_meta("who", "") == key and not echo.is_going()):
				var echo := Echo.of_moment(steps, moment)
				echo.set_meta("who", key)
				_add(echo)
	for echo in _echoes:
		if not wanted.has(echo.get_meta("who", "")):
			echo.leave()
	if wanted and not _said:
		_say("You crossed this line", "Everybody who has crossed it stands where they did.")

