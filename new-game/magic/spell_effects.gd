class_name SpellEffects
extends RefCounted
## Sends each spell to its element, and keeps what the elements share. The look
## is a few flat, hard-edged colours, big pixels and short, quick movements.


static func cast(casting: Casting) -> void:
	if not begin(casting):
		if casting.sheet:
			casting.sheet.end_spell()
	elif not casting.flies():
		landed(casting)


## Sets it off where it was aimed. False if what it was meant for has been taken or
## burnt up since.
static func begin(casting: Casting) -> bool:
	for thing: Thing in casting.target.things:
		if is_instance_valid(thing) and thing.is_inside_tree():
			casting.things.append(thing)
	if casting.things.is_empty() and casting.target.things:
		return false
	match casting.spell:
		"fire":
			FireSpells.cast(casting)
		"water":
			WaterSpells.cast(casting)
		"earth":
			EarthSpells.cast(casting)
		"wind":
			WindSpells.cast(casting)
		"spirit":
			SpiritSpells.cast(casting)
		"barrier":
			BarrierSpells.cast(casting)
		"nature":
			NatureSpells.cast(casting)
	if casting.manner.has("flash"):
		_blink(casting)
	return true


## It has arrived, and the modifiers that begin there do their part.
static func landed(casting: Casting) -> void:
	var manner := casting.manner
	if manner.needs_clock():
		casting.last(_usual_time(casting))
	if manner.is_kept() and casting.sheet:
		if not casting.is_pinned:
			var flat := casting.at - casting.caster.player.global_position
			casting.hang(casting.at + Vector3.UP * (1.15 if flat.length() > 0.8 or casting.thing else 1.7))
		casting.caster.add_child(Anchor.new(casting.sheet, casting.words.color))
	if manner.has("linger") and casting.seal == null:
		casting.caster.lay_seal(casting)
	if manner.has("leap"):
		casting.caster.add_child(Leap.new(casting, casting.thing.middle() if casting.thing else casting.at))


## How long a spell counts as going on if it is over at once by itself.
static func _usual_time(casting: Casting) -> float:
	match casting.spell:
		"fire":
			return FireSpells.burns_for(casting)
		"water":
			return Matter.STAYS_DAMP
	return Matter.STAYS_STUCK


static func _blink(casting: Casting) -> void:
	var at := casting.thing.middle() if casting.thing else casting.at + (casting.target.get("normal", Vector3.UP) as Vector3) * 0.5
	if casting.flies() or casting.words.get("seal", "") == "throw":
		at = casting.hand + casting.hand.direction_to(casting.at) * 0.6
	var star := Blink.new(casting.words, 2.4 if casting.first == null else 1.5)
	star.position = at
	casting.caster.add_child(star)
	casting.caster.add_child(Shapes.flash(at, Color.WHITE, 5.0, 9.0, 0.22))
	casting.caster.player.arm().shake(0.05)


## Fire or water thrown in a straight line.
static func bolt(casting: Casting) -> void:
	var thrown := Bolt.new()
	thrown.casting = casting
	thrown.way = (casting.at - casting.hand).normalized()
	thrown.position = casting.hand + thrown.way * 0.15
	casting.caster.add_child(thrown)


static func float_to(sheet: Thing, place: Transform3D, caster: SpellCaster) -> void:
	var from := sheet.global_transform
	var fly := caster.create_tween()
	fly.tween_method(func(t: float) -> void:
		if is_instance_valid(sheet) and sheet.spell_on:
			sheet.global_transform = from.interpolate_with(place, t), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)
