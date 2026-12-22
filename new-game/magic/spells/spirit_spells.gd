class_name SpiritSpells
extends RefCounted
## Keep company and Wake.

const COMPANY_STAYS := 20.0


static func cast(sign_name: String, _power: int, target: Dictionary, thing: Thing, caster: SpellCaster, sheet: Thing) -> void:
	var words: Dictionary = SpellBook.SPELLS.spirit
	match sign_name:
		"":
			if thing and not (thing.facts.has("seat") and thing.global_basis.y.y > 0.8):
				_remember(thing, words, caster, sheet)
			else:
				_keep_company(thing, target.at, words, caster, sheet)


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
	SpellEffects.float_to(sheet, Transform3D(Basis.looking_at(-to_player * Vector3(1, 0, 1)), beside), caster)
	var spell := SpellEffects.last("spirit", "", COMPANY_STAYS, caster, sheet, COMPANY_STAYS)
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
	SpellEffects.float_to(sheet, Transform3D(caster.player.model.global_basis.orthonormalized(), beside), caster)
	var spell := SpellEffects.last("spirit", "", 12.0, caster, sheet, 12.0)
	spell.ended.connect(func() -> void:
		go.kill()
		if is_instance_valid(ghost):
			ghost.queue_free())
