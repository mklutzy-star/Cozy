class_name NatureSpells
extends RefCounted
## Quicken and Beanstalk.

const ROTS_IN := 60.0


static func cast(sign_name: String, _power: int, target: Dictionary, thing: Thing, caster: SpellCaster, sheet: Thing) -> void:
	var words: Dictionary = SpellBook.SPELLS.nature
	match sign_name:
		"":
			if thing and thing.facts.has("soil") and not thing.bloomed:
				_quicken(thing, words, caster, sheet)
			else:
				_sprout(thing, target, caster, sheet)


## Leaves break out of a thing, the ground or a crack in the stone, and stay.
static func _sprout(thing: Thing, target: Dictionary, caster: SpellCaster, sheet: Thing) -> void:
	var sprig: Sprig
	var place: Transform3D
	sheet.collision_layer = 0
	sheet.mesh.scale = Vector3.ONE * 0.5
	if thing:
		sprig = Sprig.over(thing.mesh.mesh, clampf(thing.half_size() * 0.5, 0.05, 0.16))
		thing.look.add_child(sprig)
		place = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Matter.current.at_top(thing) + Vector3.UP * 0.05)
		caster.hud.say("The %s sprouts" % thing.facts.name.to_lower())
	else:
		# Wet ground grows more.
		var lush := 1.6 if Matter.current.water.depth_at(target.at) > 0.001 else 1.0
		var tall := (0.14 if target.stuff == "stone" else 0.28) * lush
		sprig = Sprig.patch(0.5 * lush, tall, target.normal)
		caster.add_child(sprig)
		sprig.global_position = target.at
		var turn := Shapes.upright_on(target.normal) * Basis(Vector3.RIGHT, -PI / 2.0)
		place = Transform3D(turn, target.at + target.normal * 0.03)
		sprig.add_to_group("sprigs")
		var all := caster.get_tree().get_nodes_in_group("sprigs")
		if all.size() > 16:
			all[0].queue_free()
	sprig.grow()
	SpellEffects.float_to(sheet, place, caster)
	var spell := SpellEffects.last("nature", "", ROTS_IN, caster, sheet, ROTS_IN)
	spell.ended.connect(func() -> void:
		if is_instance_valid(sheet) and sheet.is_inside_tree():
			Matter.current.remove.call_deferred(sheet))


static func _quicken(plant: Thing, words: Dictionary, caster: SpellCaster, sheet: Thing) -> void:
	var wet := plant.wet_for > 0.0
	# The paper lies on the soil and rots into it.
	sheet.collision_layer = 0
	sheet.mesh.scale = Vector3.ONE * 0.5
	var place := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.13, 0.03))
	SpellEffects.float_to(sheet, plant.global_transform * place, caster)
	var spell := SpellEffects.last("nature", "", ROTS_IN, caster, sheet, ROTS_IN)
	var stood := plant.global_position
	spell.still_there = func() -> bool: return is_instance_valid(plant) and plant.is_inside_tree() and plant.global_position.distance_to(stood) < 0.1
	spell.ended.connect(func() -> void:
		if is_instance_valid(sheet) and sheet.is_inside_tree():
			Matter.current.remove.call_deferred(sheet))
	var grow := caster.create_tween()
	var sprout := func(amount: float) -> void: plant.skin.set_shader_parameter("sprout", amount)
	if not wet:
		grow.tween_method(sprout, 1.0, 1.18, 0.5).set_trans(Tween.TRANS_SINE)
		grow.tween_interval(1.0)
		grow.tween_method(sprout, 1.18, 1.06, 0.8)
		caster.hud.say("It lifts its head a little", "The soil is dry. Pour water on it, then try again.")
		return
	grow.tween_method(sprout, 1.0, 0.25, 0.25)
	grow.tween_callback(func() -> void:
		plant.bloom()
		Inventory.current.changed.emit())
	grow.tween_method(sprout, 0.25, 1.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var leaves := Shapes.burst(plant.global_position + Vector3.UP * 0.2, words.color, 9, 0.03, 0.5, 1.4, 1.0, 0.5)
	caster.add_child(leaves)
	caster.hud.say("The plant lifts its head", "It has come into flower.")
