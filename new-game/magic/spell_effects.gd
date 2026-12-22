class_name SpellEffects
extends RefCounted
## What each spell does to the world, and what it looks like. Everything is
## drawn with a few flat, hard-edged shapes to match the detective.

const COMPANY_STAYS := 20.0
const BARRIER_STAYS := 60.0
const ROTS_IN := 60.0
## Litres a second.
const FILL_RATE := 2.0


static func play(spell: String, target: Dictionary, caster: SpellCaster, sheet: Thing) -> void:
	var words: Dictionary = SpellBook.SPELLS[spell]
	var things: Array[Thing] = []
	for thing: Thing in target.things:
		if is_instance_valid(thing) and thing.is_inside_tree():
			things.append(thing)
	var thing: Thing = things[0] if things else null
	if thing == null and target.things:
		# It was taken or burnt up while the paper burned.
		if sheet:
			sheet.end_spell()
		return
	match spell:
		"fire":
			_kindle(thing, target, words, caster)
		"water":
			if thing and thing.facts.has("litres") and thing.litres < thing.facts.litres - 0.05 and not thing.burning >= 0.0:
				_fill(thing, words, caster)
			else:
				_drench(target.at, words, caster)
		"earth":
			if thing == null:
				_raise(target.at, words, caster)
			elif things.size() >= 3 and thing.facts.has("shard"):
				_mend(things, words, caster)
			else:
				_hold_fast(thing, words, caster)
		"wind":
			_sweep(target.at, words, caster)
		"spirit":
			if thing and not (thing.facts.has("seat") and thing.global_basis.y.y > 0.8):
				_remember(thing, words, caster, sheet)
			else:
				_keep_company(thing, target.at, words, caster, sheet)
		"barrier":
			_threshold(target.gap, words, caster, sheet)
		"nature":
			if thing and thing.facts.has("soil") and not thing.bloomed:
				_quicken(thing, words, caster, sheet)
			else:
				_sprout(thing, target, caster, sheet)


## Spells with a sign round the mark.
static func play_signed(both: String, power: int, target: Dictionary, caster: SpellCaster, hand: Vector3) -> void:
	var words: Dictionary = SpellBook.SPELLS[both.get_slice("+", 0)]
	match both:
		"fire+push", "water+push":
			var bolt := Bolt.new()
			bolt.spell = both.get_slice("+", 0)
			bolt.power = power
			bolt.way = (target.at - hand).normalized()
			bolt.position = hand + bolt.way * 0.15
			caster.add_child(bolt)
		"wind+push":
			_gust((target.at - caster.player.global_position).normalized(), power, words, caster)
		"earth+part":
			_open_wall(target.door, power, words, caster)
		"earth+rise":
			var pillar := Mound.new()
			pillar.pillar = true
			pillar.tall = 1.3 + 0.5 * mini(power, 4)
			pillar.skin = _floor_skin(target.at, caster)
			pillar.position = target.at
			pillar.rider = caster.player
			var above := Matter.current.ray(target.at + Vector3.UP * 0.2, target.at + Vector3.UP * 6.0, Matter.GROUND)
			if above:
				pillar.tall = clampf(above.position.y - target.at.y - 2.0, 0.3, pillar.tall)
			caster.add_child(pillar)
			caster.add_child(Shapes.burst(target.at + Vector3.UP * 0.1, words.color, 18, 0.05, 1.0, 0.9, 1.4, 3.0))
		"wind+rise":
			var draft := Updraft.new()
			draft.tall = 3.5 + 1.5 * mini(power, 4)
			draft.player = caster.player
			draft.position = target.at
			caster.add_child(draft)


static func _buildings(caster: SpellCaster) -> Array[Node]:
	var all: Array[Node] = []
	for part: String in ["Town", "ChurchGrounds", "Castle", "DetectivesHouse"]:
		all.append(caster.get_node("../" + part))
	return all


## Paint to match whatever is underfoot, indoors or out.
static func _floor_skin(at: Vector3, caster: SpellCaster) -> Material:
	var under := Matter.current.ray(at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.5, Matter.GROUND)
	if under and under.collider != Matter.current.ground_body():
		var skin := Surface.matching(_buildings(caster), PackedVector3Array([at]), Vector3.UP)
		if skin:
			return skin
	return Matter.current.raised_ground()


static func _open_wall(door: Transform3D, power: int, words: Dictionary, caster: SpellCaster) -> void:
	if Opening.current:
		if Opening.current.is_inside(caster.player.global_position):
			caster.hud.say("The stone won't move", "You're standing in the last wall you opened.")
			return
		Opening.current.free()
	var opening := Opening.new()
	opening.player = caster.player
	opening.wide = 1.3 + 0.35 * mini(power - 1, 3)
	opening.buildings = _buildings(caster)
	caster.add_child(opening)
	opening.global_transform = door
	if opening.open():
		caster.add_child(Shapes.burst(door.origin + Vector3.UP * 1.2 - door.basis.z * 0.2, words.color, 22, 0.06, 0.7, 1.0, 1.6, 3.0))
	else:
		opening.queue_free()
		caster.hud.say("The wall is too thick", "It shivers, but there's no other side within reach.")


## Hard wind in a straight line. Fires on the way go out, or run with it.
static func _gust(way: Vector3, power: int, words: Dictionary, caster: SpellCaster) -> void:
	var from := caster.player.global_position
	var reach := 7.0 + 1.5 * power
	for n in 5:
		var side := way.cross(Vector3.UP) * (n - 2) * 0.35 + Vector3.UP * (0.3 + 0.28 * ((n * 2) % 5))
		var lefts := PackedVector3Array()
		var rights := PackedVector3Array()
		for k in 21:
			var t := k / 20.0
			var at := side * (1.0 + t) + way * reach * t + Vector3.UP * 0.08 * sin(t * 9.0 + n)
			var half := 0.045 * sin(PI * t)
			lefts.append(at - Vector3.UP * half)
			rights.append(at + Vector3.UP * half)
		var band := ribbon([lefts, rights], words.color)
		caster.add_child(band)
		band.global_position = from
		var skin: ShaderMaterial = band.material_override
		var draw := caster.create_tween()
		draw.tween_method(func(t: float) -> void:
			skin.set_shader_parameter("head", t)
			skin.set_shader_parameter("tail", t - 0.4), 0.0, 1.4, 0.7).set_delay(n * 0.06)
		draw.tween_callback(band.queue_free)
	for blaze: Blaze in Matter.current.blazes.duplicate():
		var to := blaze.global_position - from
		if blaze.is_burning() and to.length() < reach and Vector3(to.x, 0, to.z).angle_to(way) < 0.7:
			blaze.gust(way)
	for ticks in 60:
		await caster.get_tree().physics_frame
		Matter.current.blow(from + way * reach * 0.5, reach * 0.55, from + way * reach * 1.6, 11.0 + power)


static func _kindle(thing: Thing, target: Dictionary, words: Dictionary, caster: SpellCaster) -> void:
	if thing:
		Matter.current.heat(thing)
		caster.add_child(Shapes.burst(thing.flame_point(), words.pale, 9, 0.022, 0.7, 0.9, 0.6, 0.6))
	else:
		Matter.current.heat_spot(target.at, target.normal, target.stuff)
		caster.add_child(Shapes.burst(target.at + target.normal * 0.1, words.pale, 12, 0.03, 0.9, 0.9, 0.8, 0.6))


# --- Water --------------------------------------------------------------------

## Beads of water run in along the ground and climb into the vessel.
static func _fill(thing: Thing, words: Dictionary, caster: SpellCaster) -> void:
	var needed: float = thing.facts.litres - thing.litres
	var time := maxf(needed / FILL_RATE, 0.8)
	var before := thing.litres
	var pour := caster.create_tween()
	pour.tween_method(func(done: float) -> void:
		if is_instance_valid(thing):
			thing.set_water(before + needed * done), 0.0, 1.0, time).set_delay(0.7)
	var bead := SphereMesh.new()
	bead.radius = 0.03
	bead.height = 0.05
	bead.radial_segments = 6
	bead.rings = 3
	for n in int(clampf(time * 5.0, 8.0, 30.0)):
		var drop := MeshInstance3D.new()
		drop.mesh = bead
		drop.material_override = Shapes.flat(words.color if n % 3 else words.pale)
		drop.visible = false
		caster.add_child(drop)
		var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		var start := thing.global_position + out * randf_range(1.6, 2.6)
		var floor_y := thing.global_position.y
		var ground := Matter.current.ray(start + Vector3.UP, start + Vector3.DOWN * 2.0, Matter.GROUND)
		if ground:
			floor_y = ground.position.y
		var bend := out.cross(Vector3.UP) * randf_range(-0.6, 0.6)
		var run := caster.create_tween()
		run.tween_interval(time * n / clampf(time * 5.0, 8.0, 30.0))
		run.tween_callback(drop.show)
		run.tween_method(func(t: float) -> void:
			if not is_instance_valid(thing):
				return
			var goal := thing.look.global_position
			var tall: float = thing.facts.drum.y
			var flat := start.lerp(goal, t) + bend * sin(t * PI)
			# Along the ground first, then up and over the rim.
			var climb := clampf((t - 0.7) / 0.3, 0.0, 1.0)
			flat.y = lerpf(floor_y + 0.02, goal.y + tall, climb) + 0.12 * sin(climb * PI)
			drop.global_position = flat, 0.0, 1.0, 0.9)
		run.tween_callback(drop.queue_free)


## Three litres fall on a spot. The water engine takes it from there.
static func _drench(at: Vector3, words: Dictionary, caster: SpellCaster) -> void:
	var water := Matter.current.water
	var above := at + Vector3.UP * 1.3
	var roof := Matter.current.ray(at + Vector3.UP * 0.1, above, Matter.GROUND)
	if roof:
		above.y = maxf(roof.position.y - 0.1, at.y + 0.2)
	caster.add_child(Shapes.burst(above, words.pale, 10, 0.04, 0.2, 0.8, 1.4, 2.0))
	for n in 60:
		var out := Vector2.from_angle(randf() * TAU) * 0.35 * sqrt(randf())
		water.add_drop(above + Vector3(out.x, randf_range(-0.1, 0.1), out.y), Vector3.ZERO, 0.05)
		if n == 20:
			Matter.current.douse_near(at, 0.6)
		if n % 2:
			await caster.get_tree().physics_frame


# --- Earth --------------------------------------------------------------------

static func _raise(at: Vector3, words: Dictionary, caster: SpellCaster) -> void:
	var mound := Mound.new()
	mound.skin = _floor_skin(at, caster)
	mound.position = at
	mound.rider = caster.player
	caster.add_child(mound)
	caster.add_child(Shapes.burst(at + Vector3.UP * 0.1, words.color, 16, 0.05, 0.9, 0.9, 1.4, 3.0))


## A cracked jug stops leaking. Anything else holds to the spot where it stands.
static func _hold_fast(thing: Thing, words: Dictionary, caster: SpellCaster) -> void:
	if thing.leaking:
		thing.leaking = false
		caster.hud.say("The crack is sealed", "It holds water now.")
	else:
		thing.stick()
		caster.hud.say("The %s holds fast" % thing.facts.name.to_lower(), "Nothing will shift it for a minute, unless you pick it up.")
	caster.add_child(Shapes.burst(thing.global_position + Vector3.UP * 0.05, words.color, 12, 0.03, 0.4, 0.8, 1.4, 2.0))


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
	await fly.finished
	for piece in pieces:
		if is_instance_valid(piece) and piece.is_inside_tree():
			Matter.current.remove(piece)
	var jug := Items.make("jug")
	jug.leaking = not whole and not patched
	jug.home = spot
	jug.position = spot + Vector3.UP * 0.005
	Matter.current.get_parent().add_child(jug)
	jug.look.add_child(_seams(words.pale, 4 if whole or patched else 3))
	caster.add_child(Shapes.burst(spot + Vector3.UP * 0.15, words.color, 10, 0.03, 0.6, 0.8, 1.2))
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


# --- Wind ---------------------------------------------------------------------

static func _sweep(heap: Vector3, words: Dictionary, caster: SpellCaster) -> void:
	var reach := 6.0 if Inventory.current.find("besom") else 3.0
	# It draws in whatever lies around the spot, a little more from their side.
	var centre := heap + (caster.player.global_position - heap).limit_length(reach * 0.4)
	for n in 4:
		var band := ribbon(_curl(TAU * n / 4.0, reach * 0.55, 0.12 + 0.13 * n), words.color)
		caster.add_child(band)
		band.global_position = heap
		var skin: ShaderMaterial = band.material_override
		var draw := caster.create_tween()
		draw.tween_method(func(t: float) -> void:
			skin.set_shader_parameter("head", t)
			skin.set_shader_parameter("tail", t - 0.4), 0.0, 1.4, 1.5).set_delay(n * 0.08)
		draw.tween_callback(band.queue_free)
	for blaze: Blaze in Matter.current.blazes.duplicate():
		if blaze.is_burning() and blaze.global_position.distance_to(centre) < reach:
			blaze.fan()
	var ticks := 0
	while ticks < 90:
		await caster.get_tree().physics_frame
		if not Matter.current.paused:
			Matter.current.blow(centre, reach, heap, 7.0)
			ticks += 1


static func _curl(start: float, wide: float, high: float) -> Array[PackedVector3Array]:
	var lefts := PackedVector3Array()
	var rights := PackedVector3Array()
	for n in 41:
		var t := n / 40.0
		var out := Vector3(cos(start + t * 5.0), 0, sin(start + t * 5.0)) * wide * (1.0 - t * 0.93)
		var up := high + 0.25 * t * t + 0.05 * sin(t * 9.0)
		var half := 0.045 * sin(PI * clampf(t * 0.95 + 0.03, 0.0, 1.0))
		lefts.append(out + Vector3.UP * (up - half))
		rights.append(out + Vector3.UP * (up + half))
	return [lefts, rights]


static func ribbon(sides: Array[PackedVector3Array], color: Color) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	Shapes.strip(sides[0], sides[1], tool)
	return _drawn(tool.commit(), color)


static func _drawn(mesh: Mesh, color: Color) -> MeshInstance3D:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/ribbon.gdshader")
	skin.set_shader_parameter("color", color)
	skin.set_shader_parameter("head", 0.0)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


# --- Spirit -------------------------------------------------------------------

static func _keep_company(chair: Thing, at: Vector3, words: Dictionary, caster: SpellCaster, sheet: Thing) -> void:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/spirit.gdshader")
	var figure := MeshInstance3D.new()
	# With the locket it is the locket's owner; otherwise whoever was here last.
	var owner_shown := Inventory.current.find("locket") != null
	figure.mesh = SpiritBuilder.build(chair != null, owner_shown)
	figure.material_override = skin
	figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	caster.add_child(figure)
	if chair:
		figure.global_position = chair.global_position
		figure.global_rotation.y = chair.global_rotation.y
	else:
		var ground := Matter.current.ray(at + Vector3.UP, at + Vector3.DOWN * 3.0, Matter.GROUND)
		figure.global_position = ground.position if ground else at
		var to_player := caster.player.global_position - at
		figure.global_rotation.y = atan2(-to_player.x, -to_player.z)
	var motes := Shapes.burst(figure.global_position + Vector3.UP * 0.7, words.pale, 14, 0.02, 0.12, 4.0, 0.4)
	motes.one_shot = false
	motes.explosiveness = 0.0
	motes.emission_sphere_radius = 0.45
	caster.add_child(motes)
	caster.hud.say("Someone is here", "They have no face, and they do not speak." + (" The locket was theirs." if owner_shown else ""))
	var show := caster.create_tween()
	show.tween_method(func(high: float) -> void: skin.set_shader_parameter("rise", high), 0.0, 1.9, 2.2)
	# The paper hangs in the air beside them.
	var to_player := caster.player.global_position - figure.global_position
	var beside := figure.global_position + to_player.normalized().cross(Vector3.UP) * 0.55 + Vector3.UP * 1.25
	_float_to(sheet, Transform3D(Basis.looking_at(-to_player * Vector3(1, 0, 1)), beside), caster)
	var spell := _last(sheet, COMPANY_STAYS, COMPANY_STAYS, caster)
	await spell.ended
	motes.emitting = false
	show.kill()
	var leave := caster.create_tween()
	leave.tween_method(func(alpha: float) -> void: skin.set_shader_parameter("alpha", alpha), 0.62, 0.0, 1.0)
	leave.tween_callback(figure.queue_free)
	leave.tween_callback(motes.queue_free)


## A thing's pale copy goes back to where it was last picked up, and returns.
static func _remember(thing: Thing, words: Dictionary, caster: SpellCaster, sheet: Thing) -> void:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/spirit.gdshader")
	skin.set_shader_parameter("rise", 100.0)
	var ghost := MeshInstance3D.new()
	ghost.mesh = thing.mesh.mesh
	ghost.material_override = skin
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	caster.add_child(ghost)
	var now := thing.look.global_transform
	var then := now
	var moved := thing.came_from != Vector3.INF and thing.came_from.distance_to(now.origin) > 0.3
	if moved:
		then.origin = thing.came_from
	ghost.global_transform = then
	caster.hud.say("The %s remembers" % thing.facts.name.to_lower(), thing.story if moved else "Nobody has moved it.")
	var go := caster.create_tween().set_loops(3)
	go.tween_method(func(t: float) -> void:
		ghost.global_transform = then.interpolate_with(now, smoothstep(0.35, 0.85, t)).translated(Vector3.UP * (0.02 + 0.25 * sin(PI * smoothstep(0.35, 0.85, t))))
		skin.set_shader_parameter("alpha", 0.62 * smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.92, 1.0, t))), 0.0, 1.0, 4.0)
	go.finished.connect(ghost.queue_free)
	var beside := then.origin + Vector3.UP * 0.7
	_float_to(sheet, Transform3D(caster.player.model.global_basis.orthonormalized(), beside), caster)
	var spell := _last(sheet, 12.0, 12.0, caster)
	spell.ended.connect(func() -> void:
		go.kill()
		if is_instance_valid(ghost):
			ghost.queue_free())


## Starts the clock on a spell whose paper stays.
static func _last(sheet: Thing, seconds: float, fades_over: float, caster: SpellCaster) -> LastingSpell:
	var spell := LastingSpell.new()
	spell.sheet = sheet
	spell.skin = sheet.skin
	spell.lasts = seconds
	spell.fades_over = fades_over
	caster.add_child(spell)
	return spell


static func _float_to(sheet: Thing, place: Transform3D, caster: SpellCaster) -> void:
	var from := sheet.global_transform
	var fly := caster.create_tween()
	fly.tween_method(func(t: float) -> void:
		if is_instance_valid(sheet) and sheet.spell_on:
			sheet.global_transform = from.interpolate_with(place, t), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)


# --- Barrier ------------------------------------------------------------------

## White lines draw themselves corner to corner across the gap.
static func _threshold(gap: Dictionary, words: Dictionary, caster: SpellCaster, sheet: Thing) -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = Matter.BARRIER
	wall.collision_mask = 0
	caster.add_child(wall)
	wall.global_transform = Transform3D(gap.turn, gap.at)
	var half: float = gap.wide / 2.0
	var tall: float = gap.tall
	var box := BoxShape3D.new()
	box.size = Vector3(gap.wide, tall + 0.6, 0.08)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = tall / 2.0 - 0.2
	wall.add_child(shape)

	var corners: Array[Vector2] = [Vector2(-half, 0), Vector2(half, 0), Vector2(half, tall), Vector2(-half, tall)]
	var mids: Array[Vector2] = [Vector2(0, 0), Vector2(half, tall / 2.0), Vector2(0, tall), Vector2(-half, tall / 2.0)]
	var lines: Array = [[corners[0], corners[2]], [corners[1], corners[3]]]
	for n in 4:
		lines.append([mids[n], mids[(n + 1) % 4]])
		lines.append([corners[n], corners[(n + 1) % 4]])
		lines.append([corners[n], mids[(n + 1) % 4]])
		lines.append([corners[n], mids[(n + 2) % 4]])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in lines.size():
		var from: Vector2 = lines[n][0]
		var to: Vector2 = lines[n][1]
		var side := (to - from).orthogonal().normalized() * 0.011
		var start := 0.6 * n / lines.size()
		Shapes.strip(PackedVector3Array([_flat(from - side), _flat(to - side)]), PackedVector3Array([_flat(from + side), _flat(to + side)]), tool, start, start + 0.4)
	var lattice := _drawn(tool.commit(), words.pale)
	wall.add_child(lattice)
	var pane := MeshInstance3D.new()
	var glass := QuadMesh.new()
	glass.size = Vector2(gap.wide, tall)
	pane.mesh = glass
	pane.position.y = tall / 2.0
	pane.material_override = Shapes.flat(words.color, 0.16)
	wall.add_child(pane)

	var skin: ShaderMaterial = lattice.material_override
	var life := caster.create_tween()
	life.tween_method(func(t: float) -> void: skin.set_shader_parameter("head", t), 0.0, 1.05, 1.3)
	Matter.current.water.recheck.call_deferred()
	# The paper is pinned in the middle, facing whoever cast it.
	var side := signf((caster.player.global_position - (gap.at as Vector3)).dot((gap.turn as Basis).z))
	var facing := (gap.turn as Basis) * Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
	_float_to(sheet, Transform3D(facing, (gap.at as Vector3) + Vector3.UP * minf(tall * 0.55, 1.4) + facing.z * 0.05), caster)
	var spell := _last(sheet, BARRIER_STAYS, 3.0, caster)
	await spell.ended
	life.kill()
	shape.disabled = true
	pane.visible = false
	var fade := caster.create_tween()
	fade.tween_method(func(t: float) -> void: skin.set_shader_parameter("tail", t), 0.0, 1.05, 0.9)
	fade.tween_callback(wall.queue_free)
	await caster.get_tree().physics_frame
	Matter.current.water.recheck()


static func _flat(point: Vector2) -> Vector3:
	return Vector3(point.x, point.y, 0)


# --- Nature -------------------------------------------------------------------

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
	_float_to(sheet, place, caster)
	var spell := _last(sheet, ROTS_IN, ROTS_IN, caster)
	spell.ended.connect(func() -> void:
		if is_instance_valid(sheet) and sheet.is_inside_tree():
			Matter.current.remove.call_deferred(sheet))


static func _quicken(plant: Thing, words: Dictionary, caster: SpellCaster, sheet: Thing) -> void:
	var wet := plant.wet_for > 0.0
	# The paper lies on the soil and rots into it.
	sheet.collision_layer = 0
	sheet.mesh.scale = Vector3.ONE * 0.5
	var place := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.13, 0.03))
	_float_to(sheet, plant.global_transform * place, caster)
	var spell := _last(sheet, ROTS_IN, ROTS_IN, caster)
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
