class_name EarthSpells
extends RefCounted
## Mend and Open wall, and the pillar.


static func cast(casting: Casting) -> void:
	var things := casting.things
	match casting.sign_name:
		"":
			if things.is_empty():
				_raise(casting)
			elif things.size() >= 3 and things[0].facts.has("shard"):
				Mending.mend(things, casting.caster, casting.caster.hud)
			else:
				_hold_fast(casting)
		"part":
			_open_wall(casting)
		"rise":
			_pillar(casting)


static func _raise(casting: Casting) -> void:
	var at := casting.at
	var caster := casting.caster
	var mound := Mound.new()
	mound.spell = casting.last(Mound.STAYS)
	mound.tall *= clampf(casting.strength, 0.4, 3.0)
	mound.skin = Matter.current.floor_skin(at)
	mound.position = at
	mound.rider = caster.player
	casting.piece = mound
	caster.add_child(mound)
	_break_ground(at, Mound.WIDE, 0.05, caster)


## Dust rolls out, clods fly up and the ground shakes.
static func _break_ground(at: Vector3, wide: float, thud: float, caster: SpellCaster) -> void:
	var under := Matter.current.stuff_of(Matter.current.ground_body(), at)
	var earth := Color("6b5638") if under == "soil" else Color("9a8f7a")
	caster.add_child(Shapes.dust_ring(at + Vector3.UP * 0.1, Opening.DUST.lerp(earth, 0.35), wide, 20))
	for n in 3:
		caster.add_child(Shapes.clods(at + Vector3(randf_range(-0.4, 0.4), 0.1, randf_range(-0.4, 0.4)) * wide, earth.lightened(0.1 * n), 9, 0.09, 3.4))
	caster.player.arm().shake(thud)


## A cracked jug stops leaking. Anything else holds to the spot where it stands.
static func _hold_fast(casting: Casting) -> void:
	var thing := casting.thing
	var words := casting.words
	var caster := casting.caster
	if thing.leaking:
		thing.leaking = false
		casting.say("The crack is sealed", "It holds water now.")
		caster.add_child(Shapes.sparks(thing.middle(), words.pale, 16, 1.4, 0.6, 0.026, 2.0))
		caster.add_child(Shapes.flash(thing.middle(), words.color, 1.6, 3.0, 0.4))
		return
	thing.manner = casting.manner
	thing.stick()
	var grip := StoneGrip.new()
	grip.thing = thing
	caster.add_child(grip)
	if casting.manner.needs_clock():
		casting.last(Matter.STAYS_STUCK).join(grip)
	casting.say("The %s holds fast" % thing.facts.name.to_lower(), "Nothing will shift it %s, unless you pick it up." % casting.manner.how_long(Matter.STAYS_STUCK))


static func _open_wall(casting: Casting) -> void:
	var door: Transform3D = casting.target.door
	var caster := casting.caster
	if casting.first == null:
		if Opening.all.any(func(old: Opening) -> bool: return old.is_inside(caster.player.global_position)):
			casting.say("The stone won't move", "You're standing in the last wall you opened.")
			return
		while Opening.all:
			Opening.all.back().free()
	var opening := Opening.new()
	opening.player = caster.player
	opening.wide = (1.3 + 0.35 * mini(casting.power - 1, 3)) * clampf(sqrt(casting.strength), 0.7, 1.8)
	opening.buildings = Matter.current.buildings()
	caster.add_child(opening)
	opening.global_transform = door
	if opening.open():
		opening.spell = casting.last(Opening.STAYS)
		opening.spell.join(opening)
		if casting.sheet:
			# Its paper hangs on the wall beside the way in.
			var beside := door * Transform3D(Basis.IDENTITY, Vector3(opening.wide / 2.0 + 0.32, 1.45, -0.05))
			casting.pin(beside)
		caster.player.arm().shake(0.05)
	else:
		opening.queue_free()
		caster.player.arm().shake(0.03)
		caster.add_child(Shapes.smoke(door.origin + Vector3.UP * 1.2 - door.basis.z * 0.2, Opening.DUST, 8, 0.5, 0.4, 1.0))
		casting.say("The wall is too thick", "It shivers, but there's no other side within reach.")


static func _pillar(casting: Casting) -> void:
	var at := casting.at
	var caster := casting.caster
	var pillar := Mound.new()
	pillar.spell = casting.last(Mound.STAYS)
	pillar.pillar = true
	pillar.tall = (1.3 + 0.5 * mini(casting.power, 4)) * clampf(casting.strength, 0.4, 3.0)
	pillar.skin = Matter.current.floor_skin(at)
	pillar.position = at
	pillar.rider = caster.player
	var above := Matter.current.ray(at + Vector3.UP * 0.2, at + Vector3.UP * 6.0, Matter.GROUND)
	if above:
		pillar.tall = clampf(above.position.y - at.y - 2.0, 0.3, pillar.tall)
	if casting.first and is_instance_valid(casting.first.piece):
		# A row of them ends level.
		pillar.tall = clampf((casting.first.piece as Mound).top - at.y, 0.2, pillar.tall * 1.8)
	casting.piece = pillar
	caster.add_child(pillar)
	_break_ground(at, 0.95, 0.09, caster)
