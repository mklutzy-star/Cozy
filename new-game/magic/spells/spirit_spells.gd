class_name SpiritSpells
extends RefCounted
## Keep company and Wake.

const COMPANY_STAYS := 20.0
const PALE := Color("dfeaff")
## How near someone must have passed for the place to remember them.
const NEAR := 1.6
## Moments (tenths of a second) shown before and after they passed.
const BEFORE := 35
const AFTER := 65
## Footprints reach this far along the walk each way.
const WALK := 260
const STRIDE := 0.66


static func cast(sign_name: String, power: int, target: Dictionary, thing: Thing, caster: SpellCaster, sheet: Thing) -> void:
	match sign_name:
		"":
			var seat := thing != null and thing.facts.has("seat") and thing.global_basis.y.y > 0.8
			var moment := caster.steps.find(target.at, NEAR)
			if thing and not seat:
				_remember(thing, caster, sheet)
			elif thing == null and moment >= 0 and Inventory.current.find("locket") == null:
				_retrace(moment, caster, sheet)
			else:
				_keep_company(thing, target.at, caster, sheet)
		"join":
			_wake(thing, power, caster, sheet)


static func _new_skin() -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/spirit.gdshader")
	return skin


## Slow motes round something that isn't there.
static func _motes(at: Vector3, high: float) -> CPUParticles3D:
	var motes := Shapes.embers(1.0)
	motes.material_override = Shapes.flat(PALE)
	(motes.material_override as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	(motes.material_override as StandardMaterial3D).billboard_keep_scale = true
	motes.position = at + Vector3.UP * high
	motes.emission_sphere_radius = 0.45
	motes.gravity = Vector3(0, 0.12, 0)
	motes.initial_velocity_min = 0.05
	motes.initial_velocity_max = 0.25
	motes.lifetime = 2.2
	return motes


## The paper hangs in the air here, turned to the detective.
static func _hang(sheet: Thing, at: Vector3, caster: SpellCaster) -> void:
	var away := (at - caster.player.global_position) * Vector3(1, 0, 1)
	if away.length() < 0.1:
		away = caster.player.facing()
	SpellEffects.float_to(sheet, Transform3D(Basis.looking_at(away), at), caster)


# --- Keep company --------------------------------------------------------------------

## Someone faceless comes and stays a while, sitting or standing.
static func _keep_company(chair: Thing, at: Vector3, caster: SpellCaster, sheet: Thing) -> void:
	var skin := _new_skin()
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
		var way := caster.player.global_position - at
		figure.global_rotation.y = atan2(-way.x, -way.z)
	skin.set_shader_parameter("foot", figure.global_position.y)
	skin.set_shader_parameter("rise", 0.0)
	var motes := _motes(figure.global_position, 0.7)
	caster.add_child(motes)
	caster.hud.say("Someone is here", "They have no face, and they do not speak." + (" The locket was theirs." if owner_shown else ""))
	var show := caster.create_tween()
	show.tween_method(func(high: float) -> void: skin.set_shader_parameter("rise", high), 0.0, 1.9, 1.6)
	var to_player := caster.player.global_position - figure.global_position
	_hang(sheet, figure.global_position + to_player.normalized().cross(Vector3.UP) * 0.55 + Vector3.UP * 1.25, caster)
	var spell := SpellEffects.last("spirit", "", COMPANY_STAYS, caster, sheet, COMPANY_STAYS)
	await spell.ended
	motes.emitting = false
	show.kill()
	var leave := caster.create_tween()
	leave.tween_method(func(alpha: float) -> void: skin.set_shader_parameter("alpha", alpha), 0.62, 0.0, 0.8)
	leave.tween_callback(figure.queue_free)
	leave.tween_callback(motes.queue_free)


## Whoever passed here walks by again, and their footprints light up.
static func _retrace(moment: int, caster: SpellCaster, sheet: Thing) -> void:
	var steps := caster.steps
	var first := maxi(moment - BEFORE, 0)
	var last := mini(moment + AFTER, steps.spots.size() - 5)
	var spots := steps.spots.slice(first, last)
	var turns := steps.turns.slice(first, last)
	var speeds := steps.speeds.slice(first, last)
	var skin := _new_skin()
	var ghost: DetectiveModel = load("res://character/detective.scn").instantiate()
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	caster.add_child(ghost)
	ghost.become(skin)
	ghost.global_position = spots[0]
	var footprints := _footprints(moment, steps)
	caster.add_child(footprints)
	var ago := steps.seconds_ago(moment)
	caster.hud.say("The ground remembers you", "You passed here %s ago. No one else has since." % ("%d seconds" % ago if ago < 90 else "%d minutes" % roundi(ago / 60.0)))
	_hang(sheet, steps.spots[moment] + Vector3.UP * 1.9, caster)
	var ink: ShaderMaterial = footprints.material_override
	caster.create_tween().tween_method(func(shown: float) -> void: ink.set_shader_parameter("shown", shown), 0.0, 1.0, 2.5)
	var spell := SpellEffects.last("spirit", "", COMPANY_STAYS, caster, sheet, COMPANY_STAYS)
	var walk := caster.create_tween().set_loops()
	var before := [0.0]
	walk.tween_method(func(at: float) -> void:
		var n := int(at)
		var next := mini(n + 1, spots.size() - 1)
		ghost.global_position = spots[n].lerp(spots[next], at - n)
		ghost.rotation.y = lerp_angle(turns[n], turns[next], at - n)
		ghost.animate(speeds[n], maxf(at - before[0], 0.0) * PastSteps.EVERY)
		before[0] = at
		skin.set_shader_parameter("foot", ghost.global_position.y)
		var here := minf(at, spots.size() - 1 - at) / 8.0
		skin.set_shader_parameter("rise", 1.9 * clampf(at / 8.0, 0.0, 1.0))
		skin.set_shader_parameter("alpha", 0.62 * clampf(here, 0.0, 1.0)), 0.0, spots.size() - 1.0, (spots.size() - 1) * PastSteps.EVERY)
	walk.tween_interval(0.5)
	await spell.ended
	walk.kill()
	var leave := caster.create_tween().set_parallel()
	leave.tween_method(func(fade: float) -> void: ink.set_shader_parameter("fade", fade), 1.0, 0.0, 0.9)
	leave.tween_method(func(alpha: float) -> void: skin.set_shader_parameter("alpha", alpha), 0.6, 0.0, 0.7)
	leave.finished.connect(func() -> void:
		ghost.queue_free()
		footprints.queue_free())


static func _footprints(moment: int, steps: PastSteps) -> MultiMeshInstance3D:
	var places: Array[Transform3D] = []
	var gone := STRIDE
	for n in range(maxi(moment - WALK, 1), mini(moment + WALK, steps.spots.size() - 5)):
		var step := steps.spots[n] - steps.spots[n - 1]
		gone += Vector2(step.x, step.z).length()
		if gone < STRIDE or step.length() > 1.5:
			continue
		gone = 0.0
		var side := 1.0 if places.size() % 2 else -1.0
		var turn := Basis(Vector3.UP, steps.turns[n])
		var spot := steps.spots[n] + turn.x * 0.1 * side
		var ground := Matter.current.ray(spot + Vector3.UP * 0.4, spot + Vector3.DOWN * 0.5, Matter.GROUND)
		if ground:
			places.append(Transform3D(Shapes.upright_on(ground.normal) * turn, ground.position + ground.normal * 0.02))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	var sole := PlaneMesh.new()
	sole.size = Vector2(0.15, 0.31)
	many.mesh = sole
	many.instance_count = places.size()
	for n in places.size():
		many.set_instance_transform(n, places[n])
		many.set_instance_custom_data(n, Color(float(n) / maxi(places.size() - 1, 1), n % 2, 0, 0))
	var footprints := MultiMeshInstance3D.new()
	footprints.multimesh = many
	var ink := ShaderMaterial.new()
	ink.shader = load("res://magic/prints.gdshader")
	footprints.material_override = ink
	footprints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return footprints


## A thing's pale copy goes back to where it was last picked up, and returns.
static func _remember(thing: Thing, caster: SpellCaster, sheet: Thing) -> void:
	var skin := _new_skin()
	skin.set_shader_parameter("alpha", 0.0)
	var ghost := MeshInstance3D.new()
	ghost.mesh = thing.mesh.mesh
	ghost.material_override = skin
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var now := thing.look.global_transform
	var then := now
	var moved := thing.came_from != Vector3.INF and thing.came_from.distance_to(now.origin) > 0.3
	if moved:
		then.origin = thing.came_from
	ghost.transform = then
	caster.add_child(ghost)
	ghost.add_child(Shapes.trail([Color("ffffff"), Color("d5e4ff"), Color("a9c6f5"), Color("7fa3e0")], 0.13, 0.7))
	var motes := _motes(then.origin, 0.1)
	motes.emission_sphere_radius = 0.25
	caster.add_child(motes)
	caster.hud.say("The %s remembers" % thing.facts.name.to_lower(), thing.story if moved else "Nobody has moved it.")
	var go := caster.create_tween().set_loops(3)
	go.tween_method(func(t: float) -> void:
		var on := smoothstep(0.35, 0.85, t)
		ghost.global_transform = then.interpolate_with(now, on).translated(Vector3.UP * (0.02 + 0.25 * sin(PI * on)))
		skin.set_shader_parameter("alpha", 0.62 * smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.92, 1.0, t))), 0.0, 1.0, 4.0)
	_hang(sheet, then.origin + Vector3.UP * 0.7, caster)
	var spell := SpellEffects.last("spirit", "", 12.0, caster, sheet, 12.0)
	await spell.ended
	go.kill()
	ghost.queue_free()
	motes.queue_free()


# --- Wake --------------------------------------------------------------------------------

static func _wake(thing: Thing, power: int, caster: SpellCaster, sheet: Thing) -> void:
	if Awake.all.size() >= Awake.MOST:
		Awake.all[0].spell.stop()
	var life := Awake.new()
	life.thing = thing
	life.player = caster.player
	life.sheet = sheet
	life.spell = SpellEffects.last("spirit", "join", Awake.STAYS + 20.0 * (mini(power, 4) - 1), caster, sheet, 12.0)
	caster.add_child(life)
	var words: Dictionary = Awake.USUAL.merged(Awake.KINDS.get(thing.id, {}), true)
	caster.hud.say("The %s wakes up" % thing.facts.name.to_lower(), words.words)
