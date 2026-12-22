class_name BarrierSpells
extends RefCounted
## Threshold and Bubble.

const BARRIER_STAYS := 60.0


static func cast(sign_name: String, power: int, target: Dictionary, thing: Thing, caster: SpellCaster, sheet: Thing) -> void:
	match sign_name:
		"":
			_threshold(target.gap, caster, sheet)
		"pull":
			var longer := 10.0 * (mini(power, 4) - 1)
			if thing:
				_wrap(thing, Afloat.STAYS + longer, caster)
			else:
				_step_in(Bubble.STAYS + longer, caster)


static func _threshold(gap: Dictionary, caster: SpellCaster, sheet: Thing) -> void:
	var wall := Threshold.new(gap.wide, gap.tall)
	wall.transform = Transform3D(gap.turn, gap.at)
	caster.add_child(wall)
	# The paper is pinned in the middle, facing whoever cast it.
	var side := signf((caster.player.global_position - (gap.at as Vector3)).dot((gap.turn as Basis).z))
	var facing := (gap.turn as Basis) * Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
	SpellEffects.float_to(sheet, Transform3D(facing, (gap.at as Vector3) + Vector3.UP * minf(gap.tall * 0.55, 1.4) + facing.z * 0.05), caster)
	var spell := SpellEffects.last("barrier", "", BARRIER_STAYS, caster, sheet, 3.0)
	spell.ended.connect(wall.come_down)


static func _step_in(seconds: float, caster: SpellCaster) -> void:
	var bubble := Bubble.new()
	bubble.player = caster.player
	bubble.spell = SpellEffects.last("barrier", "pull", seconds, caster)
	bubble.position = caster.player.global_position + Vector3.UP * Bubble.MIDDLE
	caster.add_child(bubble)
	caster.hud.say("You're in a bubble", "It keeps the sea out, so you can walk along the bottom. From high up, it lets you down gently.")


static func _wrap(thing: Thing, seconds: float, caster: SpellCaster) -> void:
	var bubble := Afloat.new()
	bubble.thing = thing
	bubble.spell = SpellEffects.last("barrier", "pull", seconds, caster)
	bubble.position = thing.middle()
	caster.add_child(bubble)
	caster.hud.say("The %s weighs nothing now" % thing.facts.name.to_lower(), "Walk into it, or blow on it. Heat bursts it.")
