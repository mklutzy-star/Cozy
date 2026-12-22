class_name NatureSpells
extends RefCounted
## Quicken and Beanstalk.

const ROTS_IN := 25.0
## Seconds that count as its usual time, for symbols that change that.
const STAYS := 60.0
## How far from the middle things grow, in metres.
const WIDE := 1.7


static func cast(casting: Casting) -> void:
	var target := casting.target
	var thing := casting.thing
	var caster := casting.caster
	var old := Beanstalk.at_spot(target.at) if target.get("stuff", "") == "vine" else null
	if old:
		old.drink(4.0)
		caster.add_child(Growth.petals(target.at, 20, 0.6, Growth.BEAN_LEAF, 2.0))
		if casting.sheet:
			casting.sheet.end_spell()
		return
	match casting.sign_name:
		"rise":
			_beanstalk(casting)
		"":
			if thing and thing.facts.has("soil") and not thing.bloomed:
				_quicken(casting)
			else:
				_grow(casting)


## Every symbol after the first makes it taller, and it stays for longer.
static func _beanstalk(casting: Casting) -> void:
	var caster := casting.caster
	var more := clampi(casting.power, 1, 4) - 1
	var tall := (Beanstalk.TALL + 2.5 * more) * clampf(casting.strength, 0.5, 2.0)
	var plan := Beanstalk.plan(casting.at, minf(tall, Beanstalk.TALLEST))
	if plan.is_empty():
		casting.say("It has no room to grow")
		return
	var stalk := Beanstalk.new()
	stalk.player = caster.player
	stalk.full = plan.full
	stalk.lean = plan.lean
	stalk.spell = casting.last(Beanstalk.STAYS + 20.0 * more)
	stalk.position = plan.at
	caster.add_child(stalk)
	var at: Vector3 = plan.at + Vector3.UP * 0.05
	caster.add_child(Shapes.dust_ring(at, Color("b59b74"), 1.3, 20))
	caster.add_child(Shapes.clods(at, Color("6b5138"), 26, 0.16, 5.0))
	caster.add_child(Shapes.flash(at + Vector3.UP, SpellBook.SPELLS.nature.color, 2.4, 7.0, 0.8))
	caster.player.arm().shake(0.1)
	casting.say("A beanstalk shoots up", "Walk into it to climb. Water makes it taller.")


## Makes something grow, out of a thing or wherever it landed. What comes up
## depends on what is there.
static func _grow(casting: Casting) -> void:
	var thing := casting.thing
	var target := casting.target
	var caster := casting.caster
	var manner := casting.manner
	var size := clampf(sqrt(casting.strength), 0.6, 1.8)
	var words: Dictionary = SpellBook.SPELLS.nature
	var at: Vector3 = thing.middle() if thing else target.at
	var normal: Vector3 = target.get("normal", Vector3.UP)
	var growth := Growth.at_spot(at, thing)
	if growth:
		growth.refresh()
		casting.say("It grows thicker")
	else:
		growth = Growth.new()
		growth.player = caster.player
		growth.host = thing
		growth.normal = normal
		if thing:
			growth.stuff = thing.facts.stuff
			growth.reach = maxf(thing.half_size(), 0.16) * size
			growth.lush = thing.damp > 0.0 or manner.times > 1.0 or manner.is_kept()
			growth.position = thing.mesh.mesh.get_aabb().get_center()
			thing.look.add_child(growth)
		else:
			growth.stuff = target.stuff
			growth.reach = WIDE * size
			growth.open_water = target.has("open_water")
			growth.lush = Matter.current.water.depth_at(at) > 0.001 or manner.times > 1.0 or manner.is_kept()
			for blaze in Matter.current.blazes.duplicate():
				if blaze.global_position.distance_to(at) < 1.0 and not blaze.is_burning():
					growth.ash = growth.ash or blaze.stuff == "soil"
					blaze.heal()
			growth.position = at
			caster.add_child(growth)
		_tell(growth, casting)
	growth.manner = manner
	# Plants have no end. Only one that is over in a blink fades by itself.
	if manner.times < 1.0 or manner.needs_clock():
		var spell := casting.last(STAYS)
		spell.join(growth)
		spell.ended.connect(growth.go_over if manner.times < 1.0 else growth.set.bind("manner", null))
	caster.add_child(Growth.petals(at + normal * 0.15, 22, growth.reach * 0.35, Growth.BEAN_LEAF, 2.4))
	caster.add_child(Shapes.flash(at + normal * 0.5, words.color, 1.6, 5.0, 0.7))
	_pollen(at + normal * 0.3, growth.reach, caster)
	var place := Transform3D(Shapes.upright_on(normal) * Basis(Vector3.RIGHT, -PI / 2.0), at + normal * 0.03)
	if thing:
		place = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Matter.current.at_top(thing) + Vector3.UP * 0.05)
	if not manner.is_kept():
		_rot(casting.sheet, place, caster)


static func _tell(growth: Growth, casting: Casting) -> void:
	var title := "Flowers come up"
	var more := ""
	if growth.host:
		var name: String = growth.host.facts.name.to_lower()
		title = "The %s comes into blossom" % name if growth.stuff == "wood" else "The %s sprouts" % name
		more = "The wood remembers being a tree." if growth.stuff == "wood" else ""
	elif growth.open_water:
		title = "Lilies open on the water"
	elif Frost.slippery(growth.global_position) or growth.stuff == "ice":
		title = "Snowdrops push up through the frost"
	elif growth.normal.y < 0.5:
		title = "Toadflax climbs the wall"
	elif growth.ash:
		title = "Fireweed comes up through the ash"
		more = "It is always the first to come back after a fire."
	elif growth.stuff != "soil":
		title = "Mushrooms come up through the wood" if growth.stuff == "wood" else "Ferns and moss take hold"
	elif growth.by_the_sea():
		title = "Sea pinks come up through the sand"
	casting.say(title, more)


## Slow specks of gold that hang over it for a while.
static func _pollen(at: Vector3, reach: float, caster: SpellCaster) -> void:
	var specks := Shapes.sparks(at, Color("f6e7a0"), 26, 0.35, 3.4, 0.022, -0.06)
	specks.emission_sphere_radius = reach * 0.8
	specks.explosiveness = 0.35
	caster.add_child(specks)


## The paper lies where it fell and rots into the ground.
static func _rot(sheet: Thing, place: Transform3D, caster: SpellCaster) -> void:
	if sheet == null:
		return
	sheet.collision_layer = 0
	sheet.facts.rotting = true
	sheet.mesh.scale = Vector3.ONE * 0.5
	SpellEffects.float_to(sheet, place, caster)
	var rot := sheet.create_tween()
	rot.tween_method(func(spent: float) -> void: sheet.skin.set_shader_parameter("spent", spent), 0.0, 1.1, ROTS_IN)
	rot.tween_callback(func() -> void: Matter.current.remove.call_deferred(sheet))


static func _quicken(casting: Casting) -> void:
	var plant := casting.thing
	var caster := casting.caster
	var wet := plant.wet_for > 0.0
	if not casting.manner.is_kept():
		_rot(casting.sheet, plant.global_transform * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.13, 0.03)), caster)
	var grow := caster.create_tween()
	var sprout := func(amount: float) -> void: plant.skin.set_shader_parameter("sprout", amount)
	if not wet:
		grow.tween_method(sprout, 1.0, 1.18, 0.5).set_trans(Tween.TRANS_SINE)
		grow.tween_interval(1.0)
		grow.tween_method(sprout, 1.18, 1.06, 0.8)
		casting.say("It lifts its head a little", "The soil is dry. Pour water on it, then try again.")
		return
	grow.tween_method(sprout, 1.0, 0.25, 0.25)
	grow.tween_callback(func() -> void:
		plant.bloom()
		Inventory.current.changed.emit())
	grow.tween_method(sprout, 0.25, 1.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var middle := plant.global_position + Vector3.UP * 0.25
	caster.add_child(Growth.petals(middle, 10, 0.12))
	_pollen(middle, 0.25, caster)
	casting.say("The plant lifts its head", "It has come into flower.")
