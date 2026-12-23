class_name GroundActs
extends RefCounted
## What the building blocks can do with lava, mud, ice and snow that lie there already: the
## words that only the lines of elements.json for those four need. Each takes a place and an
## act with its numbers worked out, as in Acts, and gives back whether it found anything to do.

## No pool of lava is wider than this from its middle, in metres.
const WIDEST := 3.0
## Lava this far beyond the rim of a pool is still the same lava: what has run down from it.
const RAN_ON := 1.6
## A stone in water stands out of it this much, is this wide, and its foot is no deeper down
## than this.
const STANDS_OUT := 0.16
const STEP := 0.6
const DEEPEST := 4.0
## Seconds until the plants that came up on lava have burnt.
const BURNT := 1.5
## How thick the soil of lava lies there.
const SOIL := 0.035
## Ice on the ground that water has made thicker, in metres.
const THICKER := 0.012
## Ice this near to where it was hit is one with it, in metres.
const ONE_SHEET := 9.0
## Seconds that something slides on when the wind has swept it over ice, at most.
const SLIDES := 5.0
## A block of snow, in metres: how far from one to the next, along and up.
const BLOCK := Vector2(0.47, 0.255)
const EACH := 0.12


# --- Lava ---------------------------------------------------------------------------------

## The pool spreads to so many times its width, and is as hot as it was at first.
static func boil_over(spot: Acts.Spot, with: Dictionary) -> bool:
	var pool := Mound.molten_at(spot.at)
	if pool == null:
		return false
	if pool is Volcano:
		(pool as Volcano).go_on()
		return true
	var foot := Vector3(pool.global_position.x, pool.top - pool.tall, pool.global_position.z)
	var wide := minf(pool.wide * (with.wider as float), maxf(WIDEST, pool.wide))
	var more := Mound.new()
	more.wide = wide
	more.tall = clampf(wide * 0.09, 0.12, 0.24)
	more.is_molten = true
	more.rises_in = 0.01
	more.spreads_from = pool.wide / wide
	more.cools_in = MoreActs.stays(spot, with)
	more.rider = spot.caster
	more.position = foot
	pool.vanish()
	spot.world.add_child(more)
	more.bubbles = spot.show(Flecks.lasting("lava", foot + Vector3.UP * more.tall * 0.6, clampf(wide / 0.9, 1.0, 2.5)))
	for blaze in Matter.current.blazes:
		if blaze.is_burning() and blaze.global_position.distance_to(foot) < wide:
			blaze.put_out()
	return true


## Everything here that is melted is stone at once.
static func black_stone(spot: Acts.Spot) -> bool:
	var did := false
	for mound: Mound in Mound.all.duplicate():
		if mound.is_molten and mound.global_position.distance_to(spot.at) < mound.wide + RAN_ON:
			mound.quench()
			spot.show_own("black stone", mound.global_position + Vector3.UP * 0.05, clampf(mound.wide / 0.9, 0.5, 2.0))
			did = true
	return did


## Lava that comes down on open water sets at once, from the bottom up, and stands out of it
## as a stone to step on.
static func stepping_stone(spot: Acts.Spot) -> bool:
	var top := Matter.current.water_top(spot.at)
	var at := Vector3(spot.at.x, top, spot.at.z)
	var bottom := Matter.current.ray(at, at + Vector3.DOWN * DEEPEST, Matter.GROUND)
	var stone := Mound.new()
	stone.pillar = true
	stone.wide = maxf(STEP, spot.reach * 0.9)
	stone.position = bottom.position if bottom else at + Vector3.DOWN * DEEPEST
	stone.tall = top - stone.position.y + STANDS_OUT
	stone.rises_in = 0.45
	stone.rider = spot.caster
	var paint := ShaderMaterial.new()
	paint.shader = load("res://magic/molten.gdshader")
	paint.set_shader_parameter("seed", randf() * 40.0)
	stone.skin = paint
	spot.world.add_child(stone)
	stone.create_tween().tween_method(func(hot: float) -> void: paint.set_shader_parameter("hot", hot), 1.0, 0.0, 2.2)
	spot.show(Flecks.burst("black stone", at + Vector3.UP * 0.06, stone.wide / 0.9))
	spot.show(Flecks.burst("hiss", at + Vector3.UP * 0.1, 1.0))
	return true


## The plants have burnt on it, and what is left of the lava falls to rich black soil. What is
## sown there grows so many times as big.
static func black_soil(spot: Acts.Spot, with: Dictionary) -> bool:
	var pool := Mound.molten_at(spot.at)
	if pool == null:
		return false
	var foot := Vector3(pool.global_position.x, pool.top - pool.tall, pool.global_position.z)
	var reach := maxf(pool.wide * 1.2, 1.2)
	var bigger: float = with.get("bigger", 2.0)
	MoreActs.later(spot, BURNT, func(_now: Acts.Spot) -> void:
		for mound: Mound in Mound.all.duplicate():
			if mound.is_molten and mound.global_position.distance_to(foot) < mound.wide + RAN_ON:
				# It is soil from here on, so nothing solid is in the way any more.
				mound.quench()
				mound.collision_layer = 0
				mound.sink()
		var soil := Cover.lay(foot, "black soil", SOIL, reach, 1.4, INF)
		soil.bigger = bigger)
	return true


# --- Mud ----------------------------------------------------------------------------------

## Three rows of what an old kitchen garden has come up ripe, in soil that is heaped up along
## each of them. The mud goes into it.
static func field(spot: Acts.Spot, with: Dictionary) -> bool:
	if not spot.is_on_ground() or spot.normal.y < 0.6:
		return false
	var reach := maxf(with.get("reach", 1.2), spot.reach)
	var bigger := Cover.bigger_at(spot.at)
	Matter.current.water.take_mud(spot.at, reach + 0.4)
	Growth.clear(spot.at, reach * 0.8)
	var ahead := Vector3(spot.way.x, 0.0, spot.way.z)
	var growth := Growth.new()
	growth.player = spot.caster
	growth.tags = ["soil"]
	growth.reach = reach
	growth.rows = roundi(with.rows as float)
	growth.each = with.get("each", 0.1)
	growth.along = ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD
	growth.bigger = bigger
	growth.own = [[Growth.WHEAT, 1, 1.05], [Growth.CABBAGE, 1, 0.42], [Growth.LEEK, 1, 0.72]]
	growth.position = spot.at
	spot.world.add_child(growth)
	return true


## A branch of glass that lightning has melted into the ground. Its top stands out, and
## whoever takes hold of that pulls all of it out.
static func glass_root(spot: Acts.Spot) -> bool:
	var ground := spot.below(3.0)
	if ground.is_empty():
		return false
	var root := Items.make("glass_root")
	root.position = (ground.position as Vector3) + Vector3.DOWN * Items.ROOT_IS_IN
	root.rotation.y = randf() * TAU
	root.home = ground.position
	root.freeze = true
	spot.world.add_child(root)
	root.hot = Matter.STAYS_HOT * 0.5
	var at: Vector3 = ground.position
	var world := spot.world
	root.tree_exiting.connect(func() -> void:
		if is_instance_valid(world) and world.is_inside_tree() and not world.is_queued_for_deletion():
			world.add_child.call_deferred(Flecks.burst("clods", at, 1.0)), CONNECT_ONE_SHOT)
	spot.say("It has melted into the ground", "A root of glass. Take hold of it to pull it out.")
	return true


## Mud freezes as it lies, with every print in it. Nothing lies on top of it, so nobody slips.
static func harden(spot: Acts.Spot, with: Dictionary) -> bool:
	Matter.current.freeze_near(spot.at, maxf(spot.reach, 0.6) * Acts.FROST_LIES, spot.lasts(with))
	return true


# --- Ice ----------------------------------------------------------------------------------

## How far the ice goes that a place is on, in metres. 0 where there is none.
static func whole_sheet(spot: Acts.Spot) -> float:
	var far := 0.0
	var places := Matter.current.water.ice_near(spot.at, ONE_SHEET)
	for place in places:
		far = maxf(far, place.distance_to(spot.at))
	if Ice.holds(spot.at):
		far = maxf(far, Ice.current.far_end(spot.at))
	# It is seen to go in more than one place.
	for n in mini(roundi(far), 5):
		var place := places[randi() % places.size()] if not places.is_empty() else spot.at
		spot.show(Flecks.burst("meltwater", place, 0.75))
	return far


## More water freezes on to it, and it stays longer.
static func thicken(spot: Acts.Spot, with: Dictionary) -> bool:
	var seconds := spot.lasts(with)
	var reach := maxf(spot.reach, 0.9) + 0.4
	if Ice.current and (Ice.holds(spot.at) or spot.is_open_water()):
		Ice.current.thicken(spot.at, reach * 2.0, with.deep, seconds)
		spot.say("The ice is thick now", "It carries a cart.")
		return true
	if not spot.is_on_ground():
		return false
	var water := Matter.current.water
	water.fill_in(spot.at, reach, THICKER * Cards.step_of(spot.hard))
	water.freeze(spot.at, reach, seconds)
	for frost in Frost.all:
		if frost.global_position.distance_to(spot.at) < reach + frost.reach and is_instance_valid(frost.spell):
			frost.spell.lasts = maxf(frost.spell.lasts, seconds)
			frost.spell.renew(seconds)
	return true


## Everything loose on the ice slides off to the far side of it, and what lies on it is swept
## away.
static func sweep(spot: Acts.Spot, with: Dictionary) -> bool:
	var way := Vector3(spot.way.x, 0.0, spot.way.z)
	if way.length() < 0.1:
		way = spot.caster.facing() if spot.caster else Vector3.FORWARD
	way = way.normalized()
	for thing in Matter.current.things:
		if thing.is_inside_tree() and not thing.facts.has("rooted") and thing.global_position.distance_to(spot.at) < ONE_SHEET and is_over_ice(thing.global_position):
			_slide(thing, way * (with.speed as float))
	# It is seen to run over all of the ice, and the first of it is the line's own.
	for n in 2:
		spot.show(Flecks.burst("dust, sand as snow", spot.at + way * (n + 1) * 1.1, 1.0, Vector3.UP, way))
	return true


## Whether there is ice right under something, be it on the ground or on open water.
static func is_over_ice(at: Vector3) -> bool:
	if Ice.holds(at):
		return true
	var under := Matter.current.ray(at + Vector3.UP * 0.1, at + Vector3.DOWN * 0.9, Matter.GROUND | Matter.BIG)
	return not under.is_empty() and Matter.current.water.is_frozen(under.position)


## It keeps its speed for as long as there is ice under it.
static func _slide(thing: Thing, push: Vector3) -> void:
	var grip := thing.physics_material_override.friction
	thing.physics_material_override.friction = 0.0
	thing.stuck = 0.0
	thing.freeze = false
	thing.sleeping = false
	thing.linear_velocity = Vector3(push.x, thing.linear_velocity.y, push.z)
	for n in roundi(SLIDES * 10.0):
		await thing.get_tree().create_timer(0.1, false).timeout
		if not is_instance_valid(thing):
			return
		if not thing.is_inside_tree() or not is_over_ice(thing.global_position):
			break
	thing.physics_material_override.friction = grip


# --- Snow ---------------------------------------------------------------------------------

## What lies there is gone from there: it has gone into something else, or the wind has it.
static func uncover(spot: Acts.Spot, seconds := 0.7) -> bool:
	var did := false
	for cover: Cover in Cover.all.duplicate():
		if not cover.is_ground() and cover.global_position.distance_to(spot.at) < cover.reach + spot.reach * 0.5:
			cover.blow_away(seconds)
			did = true
	return did


## No footprint is left in snow or in mud this near.
static func wipe_prints(spot: Acts.Spot, reach: float) -> bool:
	for cover in Cover.all:
		if cover.global_position.distance_to(spot.at) < cover.reach + reach:
			cover.refresh(cover.stays)
	var places: Array[Transform3D] = []
	var sides: Array[int] = []
	Matter.current.water.take_prints(spot.at, reach, places, sides)
	return true


## Snow packs into blocks, three at the bottom, two on those and one on top, across the way
## that the spell went.
static func snow_blocks(spot: Acts.Spot, with: Dictionary) -> bool:
	var ground := spot.below(3.0)
	if ground.is_empty():
		return false
	var ahead := Vector3(spot.way.x, 0.0, spot.way.z)
	ahead = ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD
	var side := ahead.cross(Vector3.UP).normalized()
	var many := roundi(with.many as float)
	var row := 3
	var high := 0
	var place := 0
	for n in many:
		var at := (ground.position as Vector3) + side * (place - (row - 1) * 0.5) * BLOCK.x + Vector3.UP * (high * BLOCK.y + 0.01)
		_pack(spot, at, atan2(-ahead.x, -ahead.z), 0.35 + EACH * n)
		place += 1
		if place >= row:
			place = 0
			high += 1
			row = maxi(row - 1, 1)
	return true


static func _pack(spot: Acts.Spot, at: Vector3, turn: float, after: float) -> void:
	await spot.world.get_tree().create_timer(after, false).timeout
	if not is_instance_valid(spot.world):
		return
	var block := Items.make("snow_block")
	block.position = at
	block.rotation.y = turn
	block.home = at
	spot.world.add_child(block)
	Melts.away(block, spot.long)
	block.look.scale = Vector3(1.25, 0.3, 1.25)
	block.create_tween().tween_property(block.look, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	spot.show(Flecks.burst("hiss, steam as snow, water as snow", at + Vector3.UP * 0.1, 0.25))


## Flowers push up through the snow, and it thaws round them.
static func snowdrops(spot: Acts.Spot, with: Dictionary) -> bool:
	var ground := spot.below(3.0)
	if ground.is_empty():
		return false
	var growth := Growth.new()
	growth.player = spot.caster
	growth.normal = ground.normal
	growth.tags = ["soil"]
	growth.reach = with.get("reach", 1.2)
	growth.bigger = Cover.bigger_at(ground.position)
	growth.has_butterflies = false
	growth.own = [[Growth.SNOWDROP, roundi((with.many as float) * clampf(spot.reach / Cards.REACH, 1.0, 2.5)), (with.tall as float) * 1.25]]
	growth.position = ground.position
	spot.world.add_child(growth)
	return true


## The snow rolls itself into a ball, which goes downhill.
static func snowball(spot: Acts.Spot, with: Dictionary) -> bool:
	var ground := spot.below(3.0)
	return not ground.is_empty() and Snowball.roll(spot, ground, (with.wide as float) * 0.5) != null
