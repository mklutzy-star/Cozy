class_name WindSpells
extends RefCounted
## Sweep and Whirlwind, and the gust and the updraft.


static func cast(sign_name: String, power: int, target: Dictionary, caster: SpellCaster) -> void:
	var words: Dictionary = SpellBook.SPELLS.wind
	match sign_name:
		"":
			_sweep(target.at, words, caster)
		"pull":
			var whirl := Whirlwind.new()
			whirl.player = caster.player
			whirl.spell = SpellEffects.last("wind", "pull", Whirlwind.STAYS + 6.0 * (mini(power, 4) - 1), caster)
			whirl.position = target.at
			caster.add_child(whirl)
			caster.add_child(Shapes.dust_ring(target.at + Vector3.UP * 0.1, Opening.DUST, 1.3, 18))
			caster.hud.say("The whirlwind goes where you look", "With empty hands, tap Ride. It takes up fire, water and frost.")
		"push":
			_gust((target.at - caster.player.global_position).normalized(), power, words, caster)
		"rise":
			var draft := Updraft.new()
			draft.tall = 3.5 + 1.5 * mini(power, 4)
			draft.player = caster.player
			draft.position = target.at
			caster.add_child(draft)


static func _sweep(heap: Vector3, words: Dictionary, caster: SpellCaster) -> void:
	var reach := 6.0 if Inventory.current.find("besom") else 3.0
	# It draws in whatever lies around the spot, a little more from their side.
	var centre := heap + (caster.player.global_position - heap).limit_length(reach * 0.4)
	var under := Matter.current.stuff_of(Matter.current.ground_body(), heap)
	_draw_in_dust(heap, reach, under, caster)
	for n in 6:
		var band := SpellEffects.ribbon(_curl(TAU * n / 6.0, reach * (0.6 if n % 2 else 0.45), 0.1 + 0.11 * n), words.color)
		caster.add_child(band)
		band.global_position = heap
		var skin: ShaderMaterial = band.material_override
		var draw := caster.create_tween()
		draw.tween_method(func(t: float) -> void:
			skin.set_shader_parameter("head", t)
			skin.set_shader_parameter("tail", t - 0.4), 0.0, 1.4, 1.3).set_delay(n * 0.09)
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


## Dust runs in along the ground from all round, and spins up where it meets.
static func _draw_in_dust(heap: Vector3, reach: float, under: String, caster: SpellCaster) -> void:
	var twist := Whirl.new(under)
	twist.tall = 0.95
	twist.wide = 0.5
	twist.flecks = 16
	twist.position = heap
	caster.add_child(twist)
	twist.pass_by(1.1)
	var dust := Shapes.dust_ring(heap + Vector3.UP * 0.12, twist.tones[1], reach * 0.7, 22)
	dust.emission_ring_radius = reach * 0.8
	dust.emission_ring_inner_radius = reach * 0.6
	dust.radial_accel_min = -reach * 1.8
	dust.radial_accel_max = -reach * 1.2
	dust.tangential_accel_min = 2.0
	dust.tangential_accel_max = 3.5
	dust.damping_min = 0.0
	dust.damping_max = 0.3
	dust.scale_amount_min = 0.2
	dust.scale_amount_max = 0.45
	dust.explosiveness = 0.6
	caster.add_child(dust)


## Dust jumps off the ground as the wind goes over it.
static func _raise_dust(from: Vector3, way: Vector3, reach: float, caster: SpellCaster) -> void:
	for n in 5:
		var at := from + way * reach * (n + 0.8) / 5.0
		var under := Matter.current.ray(at + Vector3.UP * 1.5, at + Vector3.DOWN * 3.0, Matter.GROUND)
		if under:
			var tones: Array = Whirl.TONES.get(Matter.current.stuff_of(under.collider, under.position), Whirl.TONES.stone)
			var dust := Shapes.smoke(under.position + Vector3.UP * 0.15, tones[1], 7, 0.45, 0.5, 0.8)
			dust.emission_sphere_radius = 0.6
			dust.direction = (way + Vector3.UP * 0.25).normalized()
			dust.spread = 18.0
			dust.initial_velocity_min = 2.5
			dust.initial_velocity_max = 5.0
			caster.add_child(dust)
		await caster.get_tree().create_timer(0.05).timeout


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


## Hard wind in a straight line. Fires on the way go out, or run with it.
static func _gust(way: Vector3, power: int, words: Dictionary, caster: SpellCaster) -> void:
	var from := caster.player.global_position
	var reach := 7.0 + 1.5 * power
	# A cone of torn air, lying on its side.
	var cone := Whirl.new("air")
	cone.tall = reach
	cone.wide = 1.25
	cone.torn = 0.8
	cone.flecks = 54
	cone.transform = Transform3D(Shapes.upright_on(way), from + way * 0.7 + Vector3.UP * 1.05)
	caster.add_child(cone)
	cone.pass_by(0.3)
	_raise_dust(from, way, reach, caster)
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
		var band := SpellEffects.ribbon([lefts, rights], words.color)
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
