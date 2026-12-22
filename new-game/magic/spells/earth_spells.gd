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
				_mend(things, SpellBook.SPELLS.earth, casting.caster)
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
	mound.skin = SpellEffects.floor_skin(at, caster)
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


## The pieces lift, turn and fly home along arcs, then become one jug.
static func _mend(pieces: Array[Thing], words: Dictionary, caster: SpellCaster) -> void:
	if pieces.size() < 3:
		return
	var whole := pieces.size() >= 4
	var slip := Inventory.current.find("slip")
	var patched := not whole and slip != null
	var spot := pieces[0].global_position
	var rest := Matter.current.ray(spot + Vector3.UP * 0.25, spot + Vector3.DOWN * 2.0, Matter.GROUND | Matter.BIG)
	if rest:
		spot = rest.position
	var fly := caster.create_tween().set_parallel()
	for n in pieces.size():
		var piece := pieces[n]
		piece.freeze = true
		piece.collision_layer = 0
		var from := piece.global_transform
		fly.tween_method(func(t: float) -> void:
			if is_instance_valid(piece):
				var ease_in := smoothstep(0.0, 1.0, t)
				var to := Transform3D(Basis.IDENTITY, spot)
				piece.global_transform = from.interpolate_with(to, ease_in).translated(Vector3.UP * 0.35 * sin(t * PI)), 0.0, 1.0, 0.9).set_delay(n * 0.12)
	for piece in pieces:
		piece.look.add_child(Shapes.trail([Color("fff6da"), words.pale, words.color, words.color.darkened(0.35)], 0.08, 0.35))
	await fly.finished
	for piece in pieces:
		if is_instance_valid(piece) and piece.is_inside_tree():
			Matter.current.remove(piece)
	var jug := Items.make("jug")
	jug.leaking = not whole and not patched
	jug.home = spot
	jug.position = spot + Vector3.UP * 0.005
	Matter.current.get_parent().add_child(jug)
	# The seams are white-hot where they met, and cool to gold.
	var seams := _seams(Color("ffffff"), 4 if whole or patched else 3)
	jug.look.add_child(seams)
	seams.create_tween().tween_property(seams.material_override, "albedo_color", words.pale, 1.8).set_delay(0.3)
	caster.add_child(Shapes.sparks(spot + Vector3.UP * 0.15, words.pale, 26, 2.2, 0.7, 0.028, 3.0))
	caster.add_child(Shapes.flash(spot + Vector3.UP * 0.3, words.color, 2.4, 4.0, 0.5))
	if patched:
		Inventory.current.lose(slip)
		caster.hud.say("The jug is whole", "Your slip filled the missing piece.")
	elif whole:
		caster.hud.say("The jug is whole", "You can still see the cracks.")
	else:
		caster.hud.say("The jug holds together", "One piece is missing, so it leaks. A pot of slip would fill the hole.")


## Pale lines down the jug where the pieces met.
static func _seams(color: Color, count: int) -> MeshInstance3D:
	const SIDE_ON: Array[Vector2] = [Vector2(0.071, 0.0), Vector2(0.087, 0.03), Vector2(0.102, 0.1), Vector2(0.097, 0.16), Vector2(0.062, 0.21), Vector2(0.052, 0.235), Vector2(0.063, 0.26)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in count:
		var turn := Basis(Vector3.UP, TAU * n / 4.0)
		var lefts := PackedVector3Array()
		var rights := PackedVector3Array()
		for k in SIDE_ON.size():
			var wobble := 0.006 * (1 if k % 2 else -1)
			lefts.append(turn * Vector3(SIDE_ON[k].x, SIDE_ON[k].y, wobble - 0.0018))
			rights.append(turn * Vector3(SIDE_ON[k].x, SIDE_ON[k].y, wobble + 0.0018))
		Shapes.strip(lefts, rights, tool)
	var seams := MeshInstance3D.new()
	seams.mesh = tool.commit()
	seams.material_override = Shapes.flat(color, 1.0, true)
	return seams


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
	opening.buildings = SpellEffects.buildings(caster)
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
	pillar.skin = SpellEffects.floor_skin(at, caster)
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
