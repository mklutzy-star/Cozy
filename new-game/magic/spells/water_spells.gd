class_name WaterSpells
extends RefCounted
## Fill and Freeze, and the water bolt.

## Litres that fall on a spot with nothing to hold them.
const DRENCH := 3.0


static func cast(casting: Casting) -> void:
	var thing := casting.thing
	match casting.sign_name:
		"":
			if thing and thing.facts.has("litres") and thing.litres < thing.facts.litres - 0.05 and thing.burning < 0.0 and thing.frozen <= 0.0:
				_fill(casting)
			else:
				_drench(casting)
		"rest":
			_freeze(casting)
		"push":
			SpellEffects.bolt(casting)


## Water gathers over a vessel and runs down into it.
static func _fill(casting: Casting) -> void:
	var thing := casting.thing
	var caster := casting.caster
	thing.manner = casting.manner
	var ball := WaterBall.new()
	ball.litres = thing.facts.litres - thing.litres
	caster.add_child(ball)
	ball.global_position = _room_above(thing.global_position, float(thing.facts.drum.y) + 0.75)
	await ball.gather(thing.global_position, 0.75)
	if is_instance_valid(thing) and thing.is_seen():
		await ball.pour_into(thing, clampf(ball.litres / 5.0, 0.8, 2.0))
		if is_instance_valid(thing) and thing.is_seen():
			caster.add_child(Shapes.sparks(Matter.current.at_top(thing) + Vector3.UP * 0.05, SpellBook.SPELLS.water.pale, 12, 1.3, 0.5, 0.024, 6.0))
	ball.queue_free()
	if casting.manner.needs_clock():
		# It fills up again by itself for as long as this goes on.
		casting.last(Matter.STAYS_DAMP).work.append(func(delta: float) -> void:
			if is_instance_valid(thing):
				thing.add_water(minf(0.6 * delta, float(thing.facts.litres) - thing.litres)))


## Water gathers over a spot and drops. A thing there takes in what it can, and
## the water engine has the rest.
static func _drench(casting: Casting) -> void:
	var thing := casting.thing
	# On a lamp it falls on the flame, however high that is.
	var at := thing.flame_point() if thing and thing.facts.has("wick") else casting.at
	var caster := casting.caster
	var litres := DRENCH * casting.strength
	var water := Matter.current.water
	var ball := WaterBall.new()
	ball.litres = litres
	caster.add_child(ball)
	ball.global_position = _room_above(at, 1.35)
	await ball.gather(at, 0.6)
	await ball.fall(at + Vector3.UP * 0.12)
	ball.queue_free()
	Matter.current.douse_near(at, 0.75 * sqrt(casting.strength), casting.manner)
	caster.player.arm().shake(0.04)
	_crown(at + Vector3.UP * 0.02, caster)
	var left := litres
	if is_instance_valid(thing) and thing.is_seen():
		left = Matter.current.catch_water(thing, litres, casting.manner)
	for n in 60:
		var out := Vector2.from_angle(randf() * TAU)
		var fast := randf_range(0.2, 1.7)
		water.add_drop(at + Vector3(out.x * 0.12, 0.08 + randf() * 0.12, out.y * 0.12), Vector3(out.x * fast, randf_range(0.6, 2.6), out.y * fast), left / 60.0)
	if casting.manner.needs_clock():
		_spring_up(at, casting)


## The pool stays as it is, and a spring in the middle makes up for what is lost.
static func _spring_up(at: Vector3, casting: Casting) -> void:
	var water := Matter.current.water
	var wait := [2.0]
	var spell := casting.last(Matter.STAYS_DAMP)
	var pool := water.hold(at, 2.2 * maxf(sqrt(casting.strength), 1.0))
	spell.ended.connect(water.let_go.bind(pool))
	spell.work.append(func(delta: float) -> void:
		wait[0] -= delta
		if wait[0] <= 0.0:
			wait[0] = 0.2
			if water.depth_at(at) < 0.0006:
				var out := Vector2.from_angle(randf() * TAU) * 0.35
				water.add_drop(at + Vector3.UP * 0.06, Vector3(out.x, randf_range(1.0, 1.7), out.y), 0.014))


## The ring of water that a splash throws up.
static func _crown(at: Vector3, caster: SpellCaster) -> void:
	var words: Dictionary = SpellBook.SPELLS.water
	caster.add_child(Shapes.sparks(at + Vector3.UP * 0.1, words.pale, 24, 3.4, 0.55, 0.04, 8.0))
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	for n in 25:
		var way := Vector3(cos(TAU * n / 24.0), 0, sin(TAU * n / 24.0))
		inner.append(way * 0.86)
		outer.append(way + Vector3.UP * (0.55 + 0.25 * (n % 2)))
	var wall := SpellEffects.ribbon([inner, outer], words.pale)
	var skin: ShaderMaterial = wall.material_override
	skin.set_shader_parameter("head", 1.0)
	caster.add_child(wall)
	wall.global_position = at
	wall.scale = Vector3(0.15, 0.1, 0.15)
	var out := wall.create_tween().set_parallel()
	out.tween_property(wall, "scale", Vector3(0.95, 0.32, 0.95), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	out.tween_property(wall, "scale:y", 0.02, 0.2).set_delay(0.18)
	out.tween_method(func(alpha: float) -> void: skin.set_shader_parameter("alpha", alpha), 0.8, 0.0, 0.18).set_delay(0.2)
	out.chain().tween_callback(wall.queue_free)


static func _room_above(at: Vector3, high: float) -> Vector3:
	var roof := Matter.current.ray(at + Vector3.UP * 0.1, at + Vector3.UP * (high + 0.3), Matter.GROUND)
	return at + Vector3.UP * (maxf(roof.position.y - at.y - 0.3, 0.3) if roof else high)


## On open water it makes ice to walk on. Anywhere else it makes frost.
static func _freeze(casting: Casting) -> void:
	var target := casting.target
	var power := casting.power
	var caster := casting.caster
	var at := casting.at
	var wide := clampf(sqrt(casting.strength), 0.6, 2.0)
	caster.add_child(Shapes.dust_ring(at + Vector3.UP * 0.12, Color("e8f4fa"), 1.3, 14))
	caster.add_child(Shapes.sparks(at + Vector3.UP * 0.15, Color("ffffff"), 22, 2.8, 0.7, 0.03, 3.0))
	if target.has("open_water"):
		if casting.first and Ice.current:
			Ice.current.spread(at, 3.0 * wide)
			return
		var ice := Ice.new()
		ice.player = caster.player
		ice.spell = casting.last(Ice.STAYS + 10.0 * (mini(power, 4) - 1))
		caster.add_child(ice)
		ice.spread(at, (2.4 + 0.6 * mini(power, 4)) * wide)
		casting.say("The water sets hard", "Ice keeps forming under your feet for as long as the spell lasts. It's slippery.")
		return
	var reach := (1.1 + 0.3 * mini(power, 4)) * wide
	Matter.current.freeze_near(at, reach, casting.manner)
	if target.get("stuff", "") != "ice":
		var frost := Frost.new()
		frost.normal = target.get("normal", Vector3.UP)
		frost.reach = reach
		frost.spell = casting.last(Frost.STAYS)
		frost.position = at
		caster.add_child(frost)
