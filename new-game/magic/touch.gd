class_name Touch
extends RefCounted
## One touch of a spell on the world: a ball that breaks, one that stays and only brushes
## it, or the end of a beam. Everything that has a rule in Ball.DOES has a function of the
## same name in here. They run from the outside of the ball inwards: wind, water, plants,
## earth and fire, and light and dark last. Most of them only tell Matter what happened, and Matter knows the rest.

## The order they run in. What isn't listed has no part in a touch.
const ORDER: Array[String] = ["field", "blow", "dust", "soak", "mud", "chill", "steam", "rain", "spring", "rainbow", "grow", "sow", "land", "warm", "molten", "burn", "glow_stone", "shine", "hide", "memory"]
## Seconds between two touches of something that stays.
const EVERY := 0.25
## The most fires and the most drops from one touch.
const MOST_FIRES := 6
const MOST_DROPS := 60
## How fast a field sends things off, and a boiler, in metres a second.
const SHOVES := 4.0
const BURSTS := 9.0
## Seconds that nothing puts out what it has lit, with fire in a field.
const KEEPS := 60.0
## Seconds until a heap has come up, and things can grow on it.
const HEAPS := 0.85
## How much of mud is soil, and from how much Strength on it sets like brick.
const SOIL := 0.7
const BRICK := 2.0
## From how much Strength plants grow as tall as a tree.
const TREE := 2.0
## How near a bottle has to be for ink to run into it, in metres.
const FILLS := 1.0
## Litres of mud in each patch round the middle, with Area, and how many patches.
const PATCH := 7.0
const PATCHES := 8
## How fast a glowing stone rolls away, in metres a second.
const ROLLS := 1.6

var cast: PageCast
var ball: Ball
## Where it touches, which way is out of the surface there, and what that is made of.
var at: Vector3
var normal := Vector3.UP
var stuff := ""
## The thing or wall that it touches. Null in the air and on open water.
var body: Object
## How it was going, in metres a second.
var way := Vector3.ZERO
var radius := Ball.RADIUS
## How big it is as Ball.strength wants it, and how many times as strong.
var size := 0
var power := 1.0
## It only brushes past, about four times a second. Whatever that leaves on the ground, it
## leaves the first time that anything of this casting comes here.
var gentle := false
var first := false
## The share of its water that comes out now.
var share := 1.0
## With Area, how far its ring runs. Frost, plants and warmth reach as far as that.
var wide := 0.0
## Only a little of it, on the way. A zap leaves some all along.
var is_trail := false
## An arrow does everything to what it is in, and nothing to what is round it.
var only: Thing
var is_arrow := false
## What it goes round, if it does.
var circles: Node3D


## `hit` is {position, normal, collider}. In the air it has no collider.
static func of(piece: SpellBall, hit: Dictionary) -> Touch:
	var touch := Touch.new()
	touch.cast = piece.cast
	touch.ball = piece.ball
	touch.at = hit.position
	touch.normal = hit.normal if hit.normal != Vector3.ZERO else Vector3.UP
	touch.body = hit.get("collider")
	if hit.has("open_water"):
		touch.stuff = "water"
	elif touch.body:
		touch.stuff = Matter.current.stuff_of(touch.body, touch.at)
	touch.way = piece.velocity
	touch.radius = piece.radius
	touch.size = piece.size
	touch.power = piece.power
	touch.is_arrow = piece.group.is_arrow
	touch.circles = piece.group.circles if piece.group.how == "circle" else null
	return touch


## The same touch somewhere else, for what comes later.
func at_ground(ground: Dictionary) -> Touch:
	var copy := _copy()
	copy.at = ground.position
	copy.normal = ground.normal
	copy.body = ground.collider
	copy.stuff = Matter.current.stuff_of(ground.collider, ground.position)
	return copy


## The same touch for one loose thing that it passes, and nothing round that.
func at_thing(thing: Thing, going: Vector3) -> Touch:
	var copy := _copy()
	copy.at = thing.middle()
	copy.body = thing
	copy.only = thing
	copy.stuff = thing.facts.stuff
	copy.way = going
	copy.is_trail = true
	return copy


func _copy() -> Touch:
	var copy := Touch.new()
	for part: String in ["cast", "ball", "way", "radius", "size", "power", "gentle", "first", "share", "is_arrow"]:
		copy.set(part, get(part))
	return copy


func go() -> void:
	for id in ORDER:
		if ball.can(id):
			call("_" + id)


## Only what lies or grows on the ground, as far as a ring of Area runs.
func spread(reach: float) -> void:
	wide = reach
	gentle = true
	for id: String in ["chill", "grow", "warm"]:
		if ball.can(id):
			call("_" + id)


# --- What it can find out ------------------------------------------------------------------

func much(id: String) -> float:
	return ball.strength(id, size, power)


## Every loose thing this near, but not through a wall.
func _things(reach: float) -> Array[Thing]:
	if only:
		return [only]
	var near: Array[Thing] = []
	var from := at + normal * 0.08
	for thing in Matter.current.things:
		if not thing.is_inside_tree():
			continue
		var middle := thing.middle()
		if SpellField.parts(at, middle):
			continue
		if thing == body or middle.distance_to(at) < reach + thing.half_size() * 0.7 and (reach < 0.6 or Matter.current.ray(from, middle, Matter.GROUND).is_empty()):
			near.append(thing)
	return near


## It touches the ground, a floor, a wall or furniture, and not something loose.
func _is_on_ground() -> bool:
	return body != null and not body is Thing


## The ground below, up to this far down.
func _below(deep: float) -> Dictionary:
	if normal.y > 0.7 and _is_on_ground() and (body as CollisionObject3D).collision_layer & Matter.GROUND:
		return {position = at, normal = normal, collider = body}
	return Matter.current.ray(at + normal * 0.1, at + normal * 0.1 + Vector3.DOWN * deep, Matter.GROUND)


## Mud only makes one if it sets hard.
func _makes_heap() -> bool:
	return ball.can("land") and not ball.can("dust") and not gentle and not is_arrow and not is_trail and (power >= BRICK or not ball.can("mud"))


## What lies or grows on the ground waits for the heap, if one comes up here. `what` gets
## the touch on top of it.
func _on_top(what: Callable) -> void:
	if not _makes_heap():
		what.call(self)
		return
	var wait := cast.world.create_tween()
	wait.tween_interval(HEAPS)
	wait.tween_callback(func() -> void:
		var top := Matter.current.ray(at + Vector3.UP * 2.2, at + Vector3.DOWN * 4.0, Matter.GROUND)
		if top:
			what.call(at_ground(top)))


# --- Space --------------------------------------------------------------------------------

## A field that breaks shoves whatever is round it, and a boiler that bursts throws it.
func _field() -> void:
	if gentle or is_arrow:
		return
	var most := much("field")
	if only:
		only.sleeping = false
		only.apply_central_impulse((way.normalized() + Vector3.UP * 0.2) * minf(only.mass, most) * SHOVES)
		return
	var hard := SHOVES
	var reach := radius + 1.0
	if ball.can("boiler"):
		hard = BURSTS * sqrt(power)
		reach = radius + 4.0
		cast.world.add_child(Shapes.flash(at, Color("fff1d6"), 5.0, 10.0, 0.35))
		cast.player.arm().shake(clampf(0.16 - 0.012 * at.distance_to(cast.player.global_position), 0.0, 0.14))
		var gust := Gust.new()
		gust.speed = hard + 6.0
		gust.far = reach
		gust.position = at
		cast.world.add_child(gust)
	for thing in _things(reach):
		var out := thing.middle() - at
		var weaker := 1.0 - 0.6 * clampf(out.length() / reach, 0.0, 1.0)
		out.y = maxf(out.y, 0.0) + 0.3 * out.length() + 0.05
		thing.sleeping = false
		thing.apply_central_impulse(out.normalized() * minf(thing.mass, most) * hard * weaker)


# --- Wind ---------------------------------------------------------------------------------

## What stays blows all the time. SpellBall and SpellLaser see to that.
func _blow() -> void:
	if gentle or is_trail or wide > 0.0:
		return
	var gust := Gust.new()
	gust.speed = much("blow")
	# Thrown at the ground it runs on over it. Against a wall it goes outwards.
	var on := way.slide(normal)
	if way.length() > 3.0 and on.length() > way.length() * 0.6:
		gust.way = on.normalized()
	gust.position = at + normal * 0.25
	cast.world.add_child(gust)
	if power >= 2.0 and cast.player.global_position.distance_to(at) < 1.6:
		# Strong enough to jump with.
		var up := cast.world.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		up.tween_method(func(_t: float) -> void: cast.player.lift(3.0 + gust.speed * 0.35 if is_instance_valid(gust) else 5.0), 0.0, 1.0, 0.45)


# --- Water --------------------------------------------------------------------------------

func _soak() -> void:
	var matter := Matter.current
	var litres := much("soak") * share
	if only:
		matter.douse(only)
	else:
		matter.douse_near(at, radius + (0.15 if gentle else 0.5 * sqrt(much("soak") / Ball.LITRES)))
	if litres <= 0.0:
		return
	if ball.can("ink"):
		_fill_bottles()
	if stuff == "vine" and Beanstalk.at_spot(at):
		Beanstalk.at_spot(at).drink(minf(litres, 12.0))
		return
	var left := matter.catch_water(body, litres, tint()) if body is Thing else litres
	if left <= 0.0:
		return
	if gentle and body == null and stuff == "":
		# What hangs in the air drips.
		matter.water.add_drop(at + Vector3(randf_range(-0.5, 0.5), -0.8, randf_range(-0.5, 0.5)) * radius, Vector3.ZERO, left, tint())
		return
	var lie := Shapes.upright_on(normal)
	var drops := clampi(roundi(left * 6.0), 1, 5 if gentle else MOST_DROPS)
	for n in drops:
		var out := Vector2.from_angle(randf() * TAU)
		var fast := randf_range(0.2, 1.7)
		matter.water.add_drop(at + lie * Vector3(out.x * 0.12, 0.08 + randf() * 0.12, out.y * 0.12), lie * Vector3(out.x * fast, randf_range(0.6, 2.4), out.y * fast), left / drops, tint())
	if gentle or power >= 2.0:
		# A jet pushes, and a wave carries things off.
		for thing in _things(0.1 if gentle else radius + 1.5):
			var off := way.normalized() if gentle else (thing.middle() - at).normalized() + Vector3.UP * 0.2
			thing.sleeping = false
			thing.apply_central_impulse(off * minf(litres * (1.2 if gentle else 3.0), thing.mass * (0.6 if gentle else 4.0)))


## How much of its water is ink, and how much is soil.
func tint() -> Vector2:
	return Vector2(1.0 if ball.can("ink") else 0.0, SOIL if ball.can("mud") else 0.0)


## Ink runs into every bottle for it that stands near enough.
func _fill_bottles() -> void:
	for thing in _things(radius + FILLS):
		if thing.fill_up():
			cast.say("The bottle is full", "Ink of your own making. It writes as well as any.")


## It puts out what burns, and whatever it hits sticks fast in it.
func _mud() -> void:
	var matter := Matter.current
	var litres := much("mud") * share
	if only:
		matter.douse(only)
	else:
		matter.douse_near(at, radius + (0.15 if gentle else 0.4))
	if ball.can("ink"):
		_fill_bottles()
	if is_trail:
		return
	if gentle:
		_smooth_over()
		if stuff == "" or ball.is_solid() and body:
			# A lump of it that lies there doesn't run.
			return
	for thing in _things(radius + 0.1):
		if not thing.facts.has("rooted"):
			thing.stick()
	if litres > 0.0 and not _makes_heap():
		slop(litres)


## Mud lies on the ground in a low heap, or runs down the wall that it hit.
func slop(litres: float) -> void:
	# It is as much soil as water.
	var all := litres * 1.8
	var drops := clampi(roundi(all * 2.0), 1, 4 if gentle else MOST_DROPS)
	var lie := Shapes.upright_on(normal)
	# About as wide as so much of it would run by itself.
	var wide_out := 0.32 * pow(all, 1.0 / 3.0)
	for n in drops:
		var out := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * wide_out
		Matter.current.water.add_drop(at + lie * Vector3(out.x * 0.3, 0.06 + randf() * 0.1, out.y * 0.3), lie * Vector3(out.x * 1.9, randf_range(0.8, 1.7), out.y * 1.9), all / drops, tint())


## Mud that goes round somebody fills in the footprints behind them.
func _smooth_over() -> void:
	for steps in PastSteps.all:
		if steps.player == circles:
			steps.fill_in()


## On open water it makes ice to walk on. Anywhere else it makes frost.
func _chill() -> void:
	var matter := Matter.current
	var own := minf(much("chill"), 5.0) + radius * 0.5
	var reach := maxf(own, minf(wide, 5.0))
	if only:
		only.chill()
		if is_arrow and not gentle and Mending.break_up(only):
			cast.say("The jug splits", "Ice in the cracks has pushed it apart. Earth and Pull put it together again.")
		return
	if is_trail:
		matter.freeze_near(at, radius + 0.3)
		return
	if stuff == "water" and body == null:
		if gentle and not first:
			return
		if Ice.current and is_instance_valid(Ice.current.spell):
			Ice.current.spread(at, maxf(own * 2.0, wide))
			return
		var ice := Ice.new()
		ice.player = cast.player
		ice.spell = cast.after(Ice.STAYS * power)
		cast.world.add_child(ice)
		ice.spread(at, maxf(own * 2.0, wide))
		cast.say("The water sets hard", "Ice keeps forming under your feet for as long as it lasts. It's slippery.")
		return
	matter.freeze_near(at, radius + 0.3 if gentle else reach)
	if _is_on_ground() and (first or not gentle):
		_on_top(func(there: Touch) -> void: there._lay_frost(reach))


func _lay_frost(reach: float) -> void:
	if stuff == "ice" or Frost.covers(at, reach):
		return
	var frost := Frost.new()
	frost.normal = normal
	frost.reach = reach
	frost.spell = cast.clock if gentle and is_instance_valid(cast.clock) else cast.after(Frost.STAYS * power)
	frost.position = at
	cast.world.add_child(frost)


func _steam() -> void:
	if gentle or is_trail:
		if first or is_trail or randf() < 0.25:
			Matter.current.puff(at + Vector3.UP * radius, Color("eef3f6"), radius)
		return
	_leave_cloud("steam", at + normal * 0.25, maxf(much("steam"), wide))


func _rain() -> void:
	if gentle and not first or is_trail:
		return
	var low := at + normal * 0.2
	var roof := Matter.current.ray(low, low + Vector3.UP * (Cloud.HIGH + 0.5), Matter.GROUND)
	_leave_cloud("rain", low + Vector3.UP * (maxf(roof.position.y - low.y - 0.5, 0.3) if roof else Cloud.HIGH), much("rain") / Ball.LITRES)


## It rises here, and comes down where something is hidden.
func _rainbow() -> void:
	if _leaves():
		cast.world.add_child(Rainbow.new().left_by(self))


## Hot water wells up.
func _spring() -> void:
	if gentle and not first or is_trail:
		return
	var ground := _below(4.0)
	if ground:
		_leave_cloud("spring", ground.position, much("spring") / Ball.LITRES)


## Balls beside each other and above each other make one cloud bigger between them. A spell
## that ends takes along what it left.
func _leave_cloud(kind: String, there: Vector3, how_much: float) -> void:
	for cloud in Cloud.all:
		if cloud.cast == cast and cloud.what == kind and cloud.takes(there, how_much):
			return
	var made := Cloud.new(kind, how_much)
	made.cast = cast
	made.position = there
	if kind != "steam":
		made.lasts = _goes_on()
		if gentle and is_instance_valid(cast.clock):
			cast.clock.ended.connect(made.leave)
	cast.world.add_child(made)


## Seconds that something goes on which has no end of its own.
func _goes_on() -> float:
	return minf(cast.clock.left() if gentle and is_instance_valid(cast.clock) else ball.lives(false, 0), 120.0)


# --- Plants ------------------------------------------------------------------------------

func _grow() -> void:
	if gentle and not first or is_trail:
		return
	var thing := (only if only else body) as Thing
	var reach := maxf(sqrt(much("grow")) * (0.75 if gentle else 1.15), wide)
	var pots := _things(radius + 0.5).filter(func(pot: Thing) -> bool: return pot.facts.has("soil") and not pot.bloomed)
	if pots:
		for pot: Thing in pots:
			wake(pot)
	elif thing:
		plant(reach, thing)
	elif ball.can("rise_from_ash"):
		# It burns away first. Once the fire is out, it grows back thicker.
		var wait := cast.world.create_tween()
		wait.tween_interval(maxf((Blaze.BURNS_FOR.get(stuff, 1.6) as float) + 0.6, HEAPS if _makes_heap() else 0.0))
		wait.tween_callback(func() -> void: _come_up(at, reach * 1.2, true))
	elif _is_on_ground() or stuff == "water":
		_on_top(func(there: Touch) -> void:
			if gentle or not there.shoot_up():
				there.plant(reach))
	elif gentle:
		# What goes round somebody leaves a trail.
		_come_up(at, reach)


## A plant in a pot flowers, unless it is dry.
func wake(pot: Thing) -> void:
	if ball.can("lush"):
		pot.soak()
	if pot.wet_for <= 0.0 and gentle:
		return
	var sprout := func(amount: float) -> void: pot.skin.set_shader_parameter("sprout", amount)
	var grow := pot.create_tween()
	if pot.wet_for <= 0.0:
		grow.tween_method(sprout, 1.0, 1.18, 0.5).set_trans(Tween.TRANS_SINE)
		grow.tween_interval(1.0)
		grow.tween_method(sprout, 1.18, 1.06, 0.8)
		cast.say("It lifts its head a little", "The soil is dry. Water it, or put water in the spell as well.")
		return
	grow.tween_method(sprout, 1.0, 0.25, 0.25)
	grow.tween_callback(func() -> void:
		pot.bloom()
		Inventory.current.changed.emit())
	grow.tween_method(sprout, 0.25, 1.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	cast.world.add_child(Growth.petals(pot.middle() + Vector3.UP * 0.2, 10, 0.12))
	cast.say("The plant lifts its head", "It has come into flower.")


## With Strength it shoots up into a stalk to climb, as tall as the wall beside it or as a
## tree. False where it has no room for that.
func shoot_up() -> bool:
	if power < TREE or normal.y < 0.6 or not _is_on_ground():
		return false
	var tall := Beanstalk.TALL * sqrt(power / TREE) * (1.4 if ball.can("lush") else 1.0)
	var room := Beanstalk.plan(at, minf(tall, Beanstalk.TALLEST))
	if room.is_empty():
		return false
	var stalk := Beanstalk.new()
	stalk.player = cast.player
	stalk.full = room.full
	stalk.lean = room.lean
	stalk.spell = cast.after(INF if ball.can("root") else Beanstalk.STAYS * power / TREE)
	stalk.position = room.at
	cast.world.add_child(stalk)
	cast.world.add_child(Shapes.dust_ring(stalk.position + Vector3.UP * 0.05, Color("b59b74"), 1.3, 20))
	cast.world.add_child(Shapes.clods(stalk.position + Vector3.UP * 0.05, Color("6b5138"), 26, 0.16, 5.0))
	cast.player.arm().shake(0.08)
	cast.say("A beanstalk shoots up", "Walk into it to climb. Water makes it taller.")
	return true


## Something grows here. What comes up depends on what is there.
func plant(reach: float, on: Thing = null, ash := false) -> void:
	var stays := INF if ball.can("root") or ball.can("glasshouse") else Growth.STAYS * power
	var old := Growth.at_spot(at, on)
	if old:
		old.stays = maxf(old.stays, stays)
		old.refresh()
		return
	var growth := Growth.new()
	growth.player = cast.player
	growth.host = on
	growth.normal = normal
	growth.stays = stays
	growth.lush = ball.can("lush") or ash
	growth.at_once = ball.can("open_flowers") or ball.can("season")
	growth.goes_to_seed = ball.can("season")
	growth.by_night = ball.can("night_flowers")
	if on:
		growth.stuff = on.facts.stuff
		growth.reach = maxf(on.half_size(), 0.16) * clampf(reach, 0.8, 1.6)
		growth.lush = growth.lush or on.damp > 0.0
		growth.position = on.mesh.mesh.get_aabb().get_center()
		on.look.add_child(growth)
	else:
		growth.stuff = stuff
		growth.open_water = stuff == "water" and body == null
		growth.reach = clampf(reach, 0.45, Growth.WIDEST)
		growth.lush = growth.lush or Matter.current.water.depth_at(at) > 0.001
		growth.ash = ash
		for blaze: Blaze in Matter.current.blazes.duplicate():
			if blaze.global_position.distance_to(at) < 1.0 and not blaze.is_burning():
				growth.ash = growth.ash or blaze.stuff == "soil"
				blaze.heal()
		growth.position = at
		cast.world.add_child(growth)
	if not gentle:
		cast.world.add_child(Growth.petals(growth.global_position + normal * 0.15, 16, growth.reach * 0.35, Growth.BEAN_LEAF, 2.4))


## Seeds go on the wind, and come up further on.
func _sow() -> void:
	if gentle and not first or only or is_trail or not cast.may_sow(at):
		return
	var ahead := Vector3(way.x, 0, way.z)
	ahead = ahead.normalized() if ahead.length() > 0.5 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	for n in 4:
		var to := at + ahead.rotated(Vector3.UP, randf_range(-0.7, 0.7)) * (1.3 + 0.9 * n)
		cast.world.add_child(Growth.petals(at.lerp(to, 0.5) + Vector3.UP * 0.5, 5, 0.3, Growth.PODS, 0.7))
		var fly := cast.world.create_tween()
		fly.tween_interval(0.5 + 0.2 * n)
		fly.tween_callback(func() -> void: _come_up(to, 0.7))


## Grows on whatever is under this place, if there is something.
func _come_up(there: Vector3, reach: float, ash := false) -> void:
	var ground := Matter.current.ray(there + Vector3.UP * 1.0, there + Vector3.DOWN * 3.0, Matter.GROUND)
	if ground:
		at_ground(ground).plant(reach, null, ash)


# --- Earth -------------------------------------------------------------------------------

## The blow itself is done already. Now it leaves a heap.
func _land() -> void:
	if gentle or is_trail:
		return
	if cast.plan.first.pull or cast.plan.later.pull:
		var pieces := _things(SpellPull.REACH).filter(func(piece: Thing) -> bool: return piece.facts.has("shard"))
		if pieces.size() >= Mending.LEAST:
			Mending.mend(pieces, cast.world, cast.hud)
			return
	var thing := body as Thing
	if thing and thing.leaking:
		thing.leaking = false
		cast.say("The crack is sealed", "It holds water now.")
		return
	if not _makes_heap() or ball.can("molten"):
		return
	var ground := _below(5.0)
	if ground.is_empty():
		return
	var strong := much("land") / 15.0
	var heap := Mound.new()
	heap.wide = clampf(radius * 2.6 * sqrt(sqrt(power)), 0.4, 4.5)
	heap.tall = clampf(radius * 0.95 * sqrt(strong / pow(radius / Ball.RADIUS, 1.5)), 0.12, 2.0)
	heap.skin = Matter.current.floor_skin(ground.position)
	_raise(heap, ground)
	var color := Color("6b5638") if stuff == "soil" else Color("9a8f7a")
	cast.world.add_child(Shapes.dust_ring(ground.position + Vector3.UP * 0.1, color.lightened(0.25), heap.wide, 14))
	cast.player.arm().shake(clampf(0.02 * strong, 0.02, 0.09))


func _raise(heap: Mound, ground: Dictionary) -> void:
	# What has roots holds it together for good, and so does mud that has set like brick.
	heap.spell = null if ball.can("root") or ball.can("mud") else cast.after(Mound.STAYS)
	heap.position = ground.position
	heap.rider = cast.player
	heap.set_meta("stuff", "stone" if heap.is_molten else Matter.current.stuff_of(ground.collider, ground.position))
	cast.world.add_child(heap)


## Dust settles on everything round here, or only on the thing that an arrow of it hits.
func _dust() -> void:
	if _leaves() or is_arrow and only and not gentle:
		cast.world.add_child(Dust.new().left_by(self))


## Stones that the light has gone into roll out of it. They can be picked up.
func _glow_stone() -> void:
	if not _leaves():
		return
	for n in clampi(2 + size * 2, 1, 8):
		var stone := GlowStone.make(power)
		var out := Vector3.FORWARD.rotated(Vector3.UP, n * 2.4 + at.x)
		stone.position = at + normal * (radius * 0.5 + 0.15) + out * 0.12
		stone.linear_velocity = out * ROLLS * randf_range(0.6, 1.2) + normal * 2.2
		stone.home = at
		cast.world.add_child(stone)


# --- Fire --------------------------------------------------------------------------------

## Dries, thaws and melts, and lights nothing.
func _warm() -> void:
	var matter := Matter.current
	var reach := maxf(radius + 0.7 * sqrt(much("warm")), wide)
	matter.warm(at, reach + 0.6, EVERY * 1.5 if gentle else Matter.STRIKE_WARMS)
	for thing in _things(reach):
		if thing.frozen > 0.0:
			thing.thaw()
		if thing.cold > 0.6 or thing.damp > 0.6:
			matter.puff(matter.at_top(thing), Color("e8eef2"), 0.1)
		thing.cold = minf(thing.cold, 0.6)
		thing.damp = minf(thing.damp, 0.01)
	if gentle:
		return
	if is_arrow:
		_burst_open()
	if Ice.current:
		Ice.current.melt_near(at, reach)
	matter.water.melt(at, reach)
	if not ball.can("rain") and not ball.can("spring"):
		var dried := matter.water.drink(at, reach, 4.0 * much("warm") * share)
		for n in mini(ceili(dried), 5):
			matter.puff(at + Vector3(randf_range(-1, 1), 0.2, randf_range(-1, 1)) * reach * 0.6, Color("eef3f6"), 0.3)


## The steam of an arrow has nowhere to go inside what it hit. A door or a window flies
## open, and a jug flies apart.
func _burst_open() -> void:
	Matter.current.puff(at + normal * 0.15, Color("eef3f6"), 0.5)
	if body is DoorsAndWindows:
		if (body as DoorsAndWindows).burst(at):
			cast.say("It bursts open", "The steam had nowhere else to go.")
	elif only and Mending.break_up(only, 3.0):
		cast.say("The jug bursts", "The steam had nowhere else to go. Earth and Pull put it together again.")


## Melted rock, which cools to stone.
func _molten() -> void:
	if not _makes_heap():
		return
	var ground := _below(5.0)
	if ground.is_empty():
		return
	var lump := Mound.new()
	lump.wide = clampf(radius * 3.0 * sqrt(sqrt(power)), 0.5, 4.5)
	lump.tall = clampf(radius * 0.7, 0.12, 1.6)
	lump.is_molten = true
	_raise(lump, ground)


func fire_kind() -> String:
	return "black" if ball.can("black_fire") else "flare" if ball.can("flare") else ""


func _burn() -> void:
	var matter := Matter.current
	var hot := much("burn")
	var kind := fire_kind()
	for thing in _things(radius + (0.06 if gentle else 0.3)):
		thing.flame_kind = kind
		thing.fire_kept = KEEPS * power if ball.can("kept_fire") else 0.0
		# The hotter it is, the less it minds frost and damp.
		for n in clampi(roundi(hot), 1, 3):
			if thing.lit or thing.burning >= 0.0 or thing.is_queued_for_deletion():
				break
			matter.heat(thing)
	if only:
		return
	for wick in Furnishings.wicks(at, radius + 0.35):
		matter.heated.emit(wick)
	if stuff == "" or body is Thing or gentle and not first:
		return
	# As many fires as it is hot, side by side. Round melted rock they stand at its rim.
	var lie := Shapes.upright_on(normal)
	var out := radius * 3.0 * 0.6 + 0.15 if ball.can("molten") else 0.0
	for n in clampi(roundi(hot), 1, MOST_FIRES):
		var off := Vector2.from_angle(n * 2.4) * (out if out > 0.0 else sqrt(n) * maxf(0.42, radius * 0.6))
		var there := at + lie * Vector3(off.x, 0, off.y)
		var under := {position = at, normal = normal, collider = body}
		if off != Vector2.ZERO:
			under = matter.ray(there + normal * 0.4, there - normal * 0.6, Matter.GROUND | Matter.BIG)
		if under and not under.collider is Mound:
			var blaze := matter.heat_spot(under.position, under.normal, stuff if off == Vector2.ZERO else matter.stuff_of(under.collider, under.position), clampf(0.8 + 0.2 * hot, 0.7, 1.7) * (0.6 if size < 0 else 1.0), kind)
			if blaze and ball.can("kept_fire"):
				blaze.keep_going(cast.clock if gentle and is_instance_valid(cast.clock) else null)
	if kind == "flare" and not gentle:
		cast.world.add_child(Shapes.flash(at + normal * 0.5, Color("fff4d8"), 6.0, 12.0, 0.5))


# --- Light and dark ------------------------------------------------------------------------

## True where a spell breaks and leaves something of itself behind for a while.
func _leaves() -> bool:
	return not gentle and not is_trail and only == null and not is_arrow and not ball.has("space")


## What an arrow of it goes into is marked.
func _shine() -> void:
	if _leaves():
		cast.world.add_child(Shine.new().left_by(self))
	elif is_arrow and not gentle and not ball.has("dark") and not ball.has("space") and body:
		LightMark.put_on(body as Thing, at + normal * 0.25, power, cast.world)
		if body is Thing:
			cast.say("The %s is marked" % ((body as Thing).facts.name as String).to_lower(), "You can see where it is, through walls too.")


## What it touches goes out for good, unless there is fire in it as well. Where it breaks it
## leaves the dark behind.
func _hide() -> void:
	if not ball.has("fire"):
		put_out(radius + 0.25)
	if _leaves():
		cast.world.add_child(Darkness.new().left_by(self))


## Lamps and fires go out this near, without getting wet.
func put_out(reach: float) -> void:
	var matter := Matter.current
	for thing in _things(reach):
		if thing.lit or thing.burning >= 0.0:
			matter.puff(thing.flame_point(), Color("8b8783"), 0.1)
			thing.put_out()
	if only:
		return
	for wick in Furnishings.wicks(at, reach, true):
		matter.doused.emit(wick, 0.1)
	for blaze: Blaze in matter.blazes.duplicate():
		if blaze.is_burning() and blaze.global_position.distance_to(at) < reach:
			blaze.put_out()


## A thing that it hits shows where it has been. An arrow in one goes on asking it.
func _memory() -> void:
	if not _leaves():
		return
	var memory := Memory.new()
	memory.left_by(self)
	memory.lasts = maxf(memory.lasts, Memory.LASTS)
	memory.thing = body as Thing
	cast.world.add_child(memory)
