class_name BarrierSpells
extends RefCounted
## Threshold and Bubble.

const BARRIER_STAYS := 60.0


static func cast(casting: Casting) -> void:
	match casting.sign_name:
		"":
			_threshold(casting)
		"pull":
			var spell := casting.last(Bubble.STAYS + 10.0 * (mini(casting.power, 4) - 1))
			if casting.thing:
				_wrap(casting, spell)
			else:
				_step_in(casting, spell)


static func _threshold(casting: Casting) -> void:
	var gap: Dictionary = casting.target.gap
	var caster := casting.caster
	# One that stands by itself can be any size. In a gap it has to fit.
	var size := clampf(sqrt(casting.strength), 0.6, 1.7) if casting.target.get("free", false) else 1.0
	var wall := Threshold.new(gap.wide * size, gap.tall * size)
	wall.throws_back = 0.5 + casting.strength * 0.5
	wall.transform = Transform3D(gap.turn, gap.at)
	caster.add_child(wall)
	# The paper is pinned in the middle, facing whoever cast it.
	var side := signf((caster.player.global_position - (gap.at as Vector3)).dot((gap.turn as Basis).z))
	var facing := (gap.turn as Basis) * Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
	casting.pin(Transform3D(facing, (gap.at as Vector3) + Vector3.UP * minf(gap.tall * 0.55, 1.4) + facing.z * 0.05))
	var spell := casting.last(BARRIER_STAYS)
	spell.join(wall)
	spell.ended.connect(wall.come_down)


static func _step_in(casting: Casting, spell: LastingSpell) -> void:
	var caster := casting.caster
	var bubble := Bubble.new()
	bubble.player = caster.player
	bubble.spell = spell
	bubble.position = caster.player.global_position + Vector3.UP * Bubble.MIDDLE
	caster.add_child(bubble)
	casting.say("You're in a bubble", "It keeps the sea out, so you can walk along the bottom. From high up, it lets you down gently.")


static func _wrap(casting: Casting, spell: LastingSpell) -> void:
	var thing := casting.thing
	if thing.afloat:
		return
	var bubble := Afloat.new()
	bubble.thing = thing
	bubble.spell = spell
	bubble.position = thing.middle()
	casting.caster.add_child(bubble)
	casting.say("The %s weighs nothing now" % thing.facts.name.to_lower(), "Walk into it, or blow on it. Heat bursts it.")
