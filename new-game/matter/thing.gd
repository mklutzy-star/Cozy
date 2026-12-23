class_name Thing
extends RigidBody3D
## Anything loose in the world. Jolt moves it; Matter burns it, wets it and
## blows it about. Picked up, it leaves the world but keeps its state.

const WATER := Color("7fc3e8")
const ICE := Color("dff1fa")
## Melting frost comes off in drops of this many litres.
const MELT_DROP := 0.004

var id := ""
var facts: Dictionary
## What you see. The detective's hand borrows this while the thing is held.
var look := Node3D.new()
var mesh := MeshInstance3D.new()
var skin: ShaderMaterial
var home := Vector3.ZERO

var count := 1
var dips := 0
var litres := 0.0
## How much of what it holds is ink, and how much is soil, each from 0 to 1.
var tint := Vector2.ZERO
var leaking := false
var lit := false
var wet_for := 0.0
var soil_water := 0.0
## Water on its way out, until there is enough for a drop.
var dribble := 0.0
## Words that replace the usual description.
var note := ""
## Seconds that it burns for, or 0 if it doesn't burn, and seconds beside a flame until it
## catches. Both go by what it mostly is, and so does how tall its flame is.
var burns_for := 0.0
var catches_after := 1.0
## Hard frost has gone right through it. While it is frozen, a blast breaks it.
var brittle := false
## Clear ice is all round it. See IceCoat.
var iced := false
## A picture for its slot, if it isn't one of the usual things.
var picture: Texture2D
var bloomed := false
## Seconds spent next to a flame, then seconds spent burning.
var heat := 0.0
var burning := -1.0
## How its flame looks, as Flame has it.
var flame_kind := ""
## Seconds that neither wind nor water can put its fire out.
var fire_kept := 0.0
var adrift := 0.0
## Seconds left of being wet, red-hot, or stuck fast.
var damp := 0.0
var hot := 0.0
var stuck := 0.0
## Seconds its water stays frozen, and seconds of frost left on it.
var frozen := 0.0
var cold := 0.0
## Which way the nearest fire is while there is ice on it. The longer, the warmer.
var fire_near := Vector3.ZERO
## Seconds the frost on it lasts in all. Thin things thaw first.
var cold_for := Matter.STAYS_FROZEN
## Seconds left of looking wet, once the frost has gone.
var sheen := 0.0
## Where it was last picked up, and what happened there, for whoever asks its memory.
var came_from := Vector3.INF
var story := ""

var _flame: Flame
var _flame_tall := 0.0
var _held_by_ice := false
## Litres of its frost that have melted and not dripped off yet.
var _melted := 0.0
var _since_steam := 0.0
var _water: MeshInstance3D
var _soil: MeshInstance3D


func set_up(item: String, its_facts: Dictionary) -> void:
	id = item
	facts = its_facts.duplicate()
	name = item.to_pascal_case()
	count = facts.get("count", 1)
	dips = facts.get("dips", 0)
	collision_layer = Matter.BIG if facts.has("big") else Matter.SMALL
	collision_mask = Matter.GROUND | Matter.SMALL | Matter.BIG | Matter.BARRIER
	continuous_cd = not facts.has("big")
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.6
	physics_material_override.bounce = 0.05
	linear_damp = facts.get("drag", 0.1)
	angular_damp = 1.5
	skin = ItemModels.material(facts.get("paint"))
	mesh.mesh = ItemModels.mesh(facts.get("model", id))
	mesh.material_override = skin
	look.add_child(mesh)
	add_child(look)
	if facts.has("soil"):
		_soil = _disc(0.058, Color("5a4634"))
		_soil.position.y = 0.103
		skin.set_shader_parameter("sprout_from", 0.126)
	_add_shapes()
	weigh()
	freeze = facts.has("rooted")
	burns_for = Tags.number(facts.tags, "burns")
	catches_after = Tags.number(facts.tags, "catches", 1.0)
	_flame_tall = Tags.number(facts.tags, "flame")


## What it is made of and what is special about it, and the state it is in now.
func tags() -> Array:
	var all: Array = facts.tags.duplicate()
	if litres > 0.05:
		all.append("ice" if frozen > 0.0 else "water")
	if damp > 0.0 or wet_for > 0.0:
		all.append("wet")
	if lit or burning >= 0.0:
		all.append("burning")
	if hot > 4.0 or lit and (facts.get("flame", 0.0) as float) >= Tags.BIG_FLAME or burning >= 0.0 and burns_big():
		all.append("hot")
	if frozen > 0.0 or cold > 0.0 or iced:
		all.append("frozen")
		if brittle:
			all.append("cracked")
	if Charge.is_in(self):
		all.append("charged")
	return all


## It burns with a big flame, as wood does.
func burns_big() -> bool:
	return _flame_tall >= Tags.BIG_FLAME


func _enter_tree() -> void:
	Matter.current.add(self)


## The weight of the thing with everything in it. Water is 1 kg a litre.
func weigh() -> void:
	mass = maxf(facts.kg * count + litres, 0.001)


func about() -> String:
	if note:
		return note
	if id == "paper":
		return "%d sheet%s. %s" % [count, "" if count == 1 else "s", facts.about]
	if id == "ink":
		return "%s left. %s" % ["No ink" if dips == 0 else "1 dip" if dips == 1 else "%d dips" % dips, facts.about]
	if id == "plant" and bloomed:
		return "It is in flower."
	if facts.has("litres"):
		return "%.1f of %.1f litres.%s%s" % [litres, facts.litres, " It leaks." if leaking else "", " Frozen solid." if frozen > 0.0 else ""]
	return facts.get("about", "")


func badge() -> String:
	if id == "paper":
		return str(count)
	if id == "ink":
		return str(dips)
	if litres > 0.05:
		return "%.1f L" % litres
	if facts.has("page"):
		return "p. %d" % (BookPages.all.find(facts.page) + 1)
	return "lit" if lit else ""


## The middle of what you see, for aiming at.
func middle() -> Vector3:
	return look.global_transform * mesh.mesh.get_aabb().get_center()


func half_size() -> float:
	return mesh.mesh.get_aabb().size.length() / 2.0


## How far a spot is from the nearest side of it. 0 for one inside.
func gap_to(at: Vector3) -> float:
	var box := mesh.mesh.get_aabb()
	var inside := look.global_transform.affine_inverse() * at
	return inside.distance_to(inside.clamp(box.position, box.end))


func is_seen() -> bool:
	return look.is_inside_tree()


func add_water(amount: float, its_tint := Vector2.ZERO) -> float:
	if frozen > 0.0:
		return 0.0
	var taken := minf(amount, float(facts.litres) - litres)
	tint = (tint * litres + its_tint * taken) / maxf(litres + taken, 0.001)
	set_water(litres + taken)
	return taken


## Fills a bottle for ink to the brim. False if it isn't one, or is full.
func fill_up() -> bool:
	if id != "ink" or dips >= int(facts.dips):
		return false
	dips = facts.dips
	Inventory.current.changed.emit()
	return true


func set_water(amount: float) -> void:
	litres = maxf(amount, 0.0)
	weigh()
	var shape: Array = facts.water
	if _water == null:
		_water = _disc(1.0, WATER)
	_paint(_water, _tone())
	var full := litres / float(facts.litres)
	_water.visible = litres > 0.02
	_water.position.y = lerpf(shape[0], shape[2], full)
	var wide := lerpf(shape[1], shape[3], full)
	_water.scale = Vector3(wide, 1, wide)


## The colour of what is in it.
func _tone() -> Color:
	return Water.tone(WATER, tint)


func freeze_water() -> void:
	frozen = Matter.STAYS_FROZEN * 1.15
	_paint(_water, ICE)


func thaw() -> void:
	frozen = 0.0
	cold = minf(cold, 1.5)
	_paint(_water, _tone())


## Frost settles on it. If it is wet, it freezes to whatever it stands on.
func chill() -> void:
	cold_for = Matter.STAYS_FROZEN * clampf(0.5 + half_size(), 0.55, 1.1) * randf_range(0.88, 1.08)
	cold = cold_for
	if litres > 0.05:
		freeze_water()
	if damp > 0.0 and is_inside_tree():
		damp = 0.01
		stuck = cold_for
		_held_by_ice = true
		freeze = true


## The frost shrinks and drips. A fire beside it makes that many times as fast.
func _thaw_a_little(delta: float) -> void:
	var by := delta * (1.0 + Matter.FIRE_THAWS * fire_near.length())
	if frozen > 0.0:
		frozen -= by
		_paint(_water, _tone().lerp(ICE, clampf(frozen / 9.0, 0.0, 1.0)))
		if frozen <= 0.0:
			thaw()
	if cold <= 0.0:
		return
	cold -= by
	skin.set_shader_parameter("frost", clampf(cold / cold_for, 0.0, 1.0))
	if is_seen():
		skin.set_shader_parameter("fire_near", look.global_basis.orthonormalized().inverse() * fire_near)
		_melted += by / cold_for * 0.25 * half_size()
		if _melted > MELT_DROP:
			_drip()
	_since_steam += delta
	if fire_near.length() > 0.3 and _since_steam > 0.45 and is_seen():
		_since_steam = 0.0
		Matter.current.puff(Matter.current.at_top(self), Color("eef4f7"), 0.06 + 0.1 * half_size())
	if cold <= 0.0:
		sheen = 14.0
		# A fire dries it as well.
		brittle = false
		if burns_for > 0.0 and fire_near.length() < 0.2:
			damp = maxf(damp, 10.0)
		if _held_by_ice:
			stuck = minf(stuck, 0.01)
		_held_by_ice = false


## One drop is seen to run down it, and the water comes off at its foot.
func _drip() -> void:
	var box := mesh.mesh.get_aabb()
	var turn := randf() * TAU
	var out := box.get_center() + Vector3(cos(turn) * box.size.x, 0.0, sin(turn) * box.size.z) * 0.52
	var from := look.global_transform * Vector3(out.x, box.position.y + box.size.y * randf_range(0.2, 0.9), out.z)
	Matter.current.water.add_drop(from, Vector3.ZERO, 0.0)
	Matter.current.water.add_drop(look.global_transform * Vector3(out.x, box.position.y + 0.02, out.z), Vector3.ZERO, minf(_melted, MELT_DROP * 1.5))
	_melted = 0.0


func soak() -> void:
	wet_for = Matter.SOIL_STAYS_WET
	_paint(_soil, Color("33261d"))


func dry_out() -> void:
	_paint(_soil, Color("5a4634"))


func light_up() -> void:
	lit = true
	_show_flame(facts.wick, facts.get("flame", 0.055))
	skin.set_shader_parameter("glow", 0.9 if facts.has("sheltered") else 0.0)


func put_out() -> void:
	if fire_kept > 0.0:
		return
	lit = false
	burning = -1.0
	heat = 0.0
	skin.set_shader_parameter("glow", 0.0)
	if _flame:
		_flame.queue_free()
		_flame = null


func catch_fire() -> void:
	burning = 0.0
	_show_flame(Vector3(0, mesh.mesh.get_aabb().size.y * 0.45 if burns_big() else 0.01, 0), _flame_tall)


func flame_point() -> Vector3:
	return _flame.global_position if _flame and not lit else look.global_transform * (facts.get("wick", Vector3(0, 0.05, 0)) as Vector3)


func wet() -> void:
	if burns_for > 0.0:
		damp = maxf(damp, Matter.STAYS_DAMP)
		skin.set_shader_parameter("damp", 1.0)


func heat_up() -> void:
	hot = Matter.STAYS_HOT
	skin.set_shader_parameter("heat", 0.8)


## Wet clay bakes hard in the heat, and is no wet clay any more.
func bake() -> void:
	note = facts.bakes
	facts.baked = true
	facts.tags = (facts.tags as Array).filter(func(word: String) -> bool: return word != "water")


## It is held to whatever it stands on.
func stick() -> void:
	stuck = Matter.STAYS_STUCK
	freeze = true


## Drying, cooling and coming loose.
func settle(delta: float) -> void:
	fire_kept = maxf(fire_kept - delta, 0.0)
	if damp > 0.0:
		damp -= delta
		skin.set_shader_parameter("damp", clampf(damp / 20.0, 0.0, 1.0))
	if hot > 0.0:
		hot -= delta
		skin.set_shader_parameter("heat", 0.8 * clampf(hot / Matter.STAYS_HOT, 0.0, 1.0))
	if frozen > 0.0 or cold > 0.0:
		_thaw_a_little(delta)
	elif sheen > 0.0:
		sheen -= delta
		skin.set_shader_parameter("wet", clampf(sheen / 8.0, 0.0, 1.0))
	if stuck > 0.0:
		stuck -= delta
		if stuck <= 0.0 and is_inside_tree():
			freeze = facts.has("rooted")


func bloom() -> void:
	bloomed = true
	mesh.mesh = ItemModels.mesh("pot_bloom")


## Draws a bright line round the thing, or takes it away.
func outline(on: bool) -> void:
	mesh.material_overlay = Shapes.outline() if on else null


## Hands over the look, to be carried.
func lend_look(hand: Node3D) -> void:
	look.get_parent().remove_child(look)
	hand.add_child(look)
	look.basis = Basis.from_euler(facts.get("hold", Vector3.ZERO))
	look.position = look.basis * -(facts.get("grip", Vector3.ZERO) as Vector3)
	look.reset_physics_interpolation()


func return_look() -> void:
	if look.get_parent() != self:
		look.get_parent().remove_child(look)
		add_child(look)
		look.transform = Transform3D.IDENTITY


func _show_flame(at: Vector3, tall: float) -> void:
	if _flame:
		_flame.queue_free()
	_flame = Flame.new()
	_flame.tall = tall
	_flame.kind = flame_kind
	_flame.position = at
	look.add_child(_flame)


func _disc(radius: float, color: Color) -> MeshInstance3D:
	var disc := MeshInstance3D.new()
	disc.mesh = Shapes.disc()
	disc.scale = Vector3(radius, 1, radius)
	disc.material_override = Shapes.flat(color, 1.0, true)
	look.add_child(disc)
	return disc


func _paint(disc: MeshInstance3D, color: Color) -> void:
	if disc:
		(disc.material_override as StandardMaterial3D).albedo_color = color


func _add_shapes() -> void:
	if facts.has("hull"):
		_shape(mesh.mesh.create_convex_shape(true, false), Vector3.ZERO)
	elif facts.has("drum"):
		var drum := CylinderShape3D.new()
		drum.radius = facts.drum.x
		drum.height = facts.drum.y
		_shape(drum, Vector3(0, facts.drum.y / 2.0, 0))
	elif facts.has("seat"):
		_box(Vector3(0.42, 0.468, 0.42), Vector3(0, 0.234, 0))
		_box(Vector3(0.42, 0.48, 0.04), Vector3(0, 0.71, 0.18))
	else:
		var size: Vector3 = facts.box
		_box(size, Vector3(0, facts.get("low", 0.0) + size.y / 2.0, 0))


func _box(size: Vector3, at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_shape(box, at)


func _shape(shape: Shape3D, at: Vector3) -> void:
	# Jolt rounds corners by the margin, which has to stay inside thin things.
	shape.margin = 0.002
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	add_child(collision)
