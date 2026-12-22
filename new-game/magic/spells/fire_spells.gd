class_name FireSpells
extends RefCounted
## Kindle and Wisp, and the fire bolt.


static func cast(casting: Casting) -> void:
	match casting.sign_name:
		"":
			_kindle(casting)
		"rest":
			_wisp(casting)
		"push":
			SpellEffects.bolt(casting)


## How long what it lights usually burns.
static func burns_for(casting: Casting) -> float:
	var thing := casting.thing
	if thing == null:
		return Blaze.BURNS_FOR.get(casting.target.get("stuff", ""), 1.6)
	return Matter.BURNS_FOR.get(thing.facts.stuff, 60.0 if thing.facts.has("wick") else Matter.STAYS_HOT)


## A ring of small flames runs round the seal, closes in, and the fire leaps up.
static func _kindle(casting: Casting) -> void:
	var thing := casting.thing
	var target := casting.target
	var caster := casting.caster
	var words: Dictionary = SpellBook.SPELLS.fire
	var at: Vector3 = thing.flame_point() if thing else target.at
	var normal: Vector3 = target.get("normal", Vector3.UP)
	if thing == null or not thing.facts.has("wick"):
		var wide: float = clampf(thing.half_size(), 0.25, 0.7) if thing else (0.2 if target.get("stuff") == "lamp" else 0.42)
		_ring_of_flames(thing.global_position if thing else at, normal, wide, caster)
		await caster.get_tree().create_timer(0.16).timeout
		if target.things and not is_instance_valid(thing):
			return
	if thing:
		Matter.current.heat(thing, casting.manner)
		if thing.facts.has("wick") and casting.manner.has("linger"):
			_light_again(casting)
	else:
		Matter.current.heat_spot(at, normal, target.stuff, casting.manner)
	caster.add_child(Shapes.sparks(at + normal * 0.1, words.pale, 22, 2.6, 0.9, 0.034, -0.8))
	caster.add_child(Shapes.flash(at + normal * 0.4, Flame.LIGHT, 2.2, 5.5, 0.4))
	if thing == null and target.stuff == "water":
		for n in 3:
			Matter.current.puff(at + Vector3(randf_range(-0.2, 0.2), 0.1 + 0.2 * n, randf_range(-0.2, 0.2)), Color("eef3f6"), 0.34)


## A candle that lights itself again whenever it goes out, for as long as this goes
## on.
static func _light_again(casting: Casting) -> void:
	var thing := casting.thing
	var out_for := [0.0]
	casting.last(burns_for(casting)).work.append(func(delta: float) -> void:
		if not is_instance_valid(thing) or thing.lit or not thing.is_seen():
			out_for[0] = 0.0
			return
		out_for[0] += delta
		if out_for[0] > 1.6:
			out_for[0] = 0.0
			Matter.current.heat(thing, casting.manner)
			casting.caster.add_child(Shapes.sparks(thing.flame_point(), SpellBook.SPELLS.fire.pale, 8, 1.0, 0.4, 0.02, 2.0)))


static func _ring_of_flames(at: Vector3, normal: Vector3, wide: float, caster: SpellCaster) -> void:
	var lie := Shapes.upright_on(normal)
	for n in 8:
		var out := lie * Vector3(cos(TAU * n / 8.0), 0, sin(TAU * n / 8.0)) * wide
		var hit := Matter.current.ray(at + out + normal * 0.4, at + out - normal * 0.5, Matter.GROUND | Matter.BIG)
		var flame := Flame.new()
		flame.tall = randf_range(0.2, 0.3)
		flame.shines = false
		flame.warms = false
		caster.add_child(flame)
		var from: Vector3 = hit.position if hit else at + out
		flame.global_position = from
		flame.scale = Vector3.ONE * 0.05
		var life := flame.create_tween()
		life.tween_property(flame, "scale", Vector3.ONE, 0.12).set_delay(n * 0.018)
		life.tween_method(func(t: float) -> void: flame.global_position = from.lerp(at, t * t), 0.0, 0.85, 0.22)
		life.tween_callback(flame.queue_free)


static func _wisp(casting: Casting) -> void:
	var count := clampi(casting.power, 1, 3)
	var hand := casting.hand
	var caster := casting.caster
	for old: Wisp in Wisp.all.duplicate():
		old.go_out()
	var spell := casting.last(Wisp.STAYS)
	for n in count:
		var wisp := Wisp.new()
		wisp.player = caster.player
		wisp.spell = spell
		wisp.size = clampf(sqrt(casting.strength), 0.7, 1.8)
		wisp.place = n
		wisp.position = hand
		caster.add_child(wisp)
	caster.add_child(Shapes.sparks(hand, SpellBook.SPELLS.fire.pale, 18, 2.2, 0.7, 0.03, 1.0))
	caster.add_child(Shapes.flash(hand, Flame.LIGHT, 1.8, 5.0, 0.4))
	casting.say("A wisp hops out of the paper" if count == 1 else "%d wisps hop out of the paper" % count,
		("It follows you and lights" if count == 1 else "They follow you and light") + " what you look at. With empty hands, point at something and press Send.")
