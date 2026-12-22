class_name WaterSpells
extends RefCounted
## Fill and Freeze, and the water bolt.

## Litres that fall on a spot with nothing to hold them.
const DRENCH := 3.0


static func cast(sign_name: String, power: int, target: Dictionary, thing: Thing, caster: SpellCaster, hand: Vector3) -> void:
	match sign_name:
		"":
			if thing and thing.facts.has("litres") and thing.litres < thing.facts.litres - 0.05 and thing.burning < 0.0 and thing.frozen <= 0.0:
				_fill(thing, caster)
			else:
				_drench(target.at, thing, caster)
		"rest":
			_freeze(target, power, caster)
		"push":
			SpellEffects.bolt("water", power, target, hand, caster)


## Water gathers over a vessel and runs down into it.
static func _fill(thing: Thing, caster: SpellCaster) -> void:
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


## Water gathers over a spot and drops. A thing there takes in what it can, and
## the water engine has the rest.
static func _drench(at: Vector3, thing: Thing, caster: SpellCaster) -> void:
	var water := Matter.current.water
	var ball := WaterBall.new()
	ball.litres = DRENCH
	caster.add_child(ball)
	ball.global_position = _room_above(at, 1.35)
	await ball.gather(at, 0.6)
	await ball.fall(at + Vector3.UP * 0.12)
	ball.queue_free()
	Matter.current.douse_near(at, 0.75)
	caster.player.arm().shake(0.04)
	_crown(at + Vector3.UP * 0.02, caster)
	var left := DRENCH
	if is_instance_valid(thing) and thing.is_seen():
		left = Matter.current.catch_water(thing, DRENCH)
	for n in 60:
		var out := Vector2.from_angle(randf() * TAU)
		var fast := randf_range(0.2, 1.7)
		water.add_drop(at + Vector3(out.x * 0.12, 0.08 + randf() * 0.12, out.y * 0.12), Vector3(out.x * fast, randf_range(0.6, 2.6), out.y * fast), left / 60.0)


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
static func _freeze(target: Dictionary, power: int, caster: SpellCaster) -> void:
	var at: Vector3 = target.at
	caster.add_child(Shapes.dust_ring(at + Vector3.UP * 0.12, Color("e8f4fa"), 1.3, 14))
	caster.add_child(Shapes.sparks(at + Vector3.UP * 0.15, Color("ffffff"), 22, 2.8, 0.7, 0.03, 3.0))
	if target.has("open_water"):
		var ice := Ice.new()
		ice.player = caster.player
		ice.spell = SpellEffects.last("water", "rest", Ice.STAYS + 10.0 * (mini(power, 4) - 1), caster)
		caster.add_child(ice)
		ice.spread(at, 2.4 + 0.6 * mini(power, 4))
		caster.hud.say("The water sets hard", "Ice keeps forming under your feet for as long as the spell lasts. It's slippery.")
		return
	var reach := 1.1 + 0.3 * mini(power, 4)
	Matter.current.freeze_near(at, reach)
	if target.get("stuff", "") != "ice":
		var frost := Frost.new()
		frost.normal = target.get("normal", Vector3.UP)
		frost.reach = reach
		frost.position = at
		caster.add_child(frost)
