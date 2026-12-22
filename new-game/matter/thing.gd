class_name Thing
extends RigidBody3D
## Anything loose in the world. Jolt moves it; Matter burns it, wets it and
## blows it about. Picked up, it leaves the world but keeps its state.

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
var leaking := false
var lit := false
var wet_for := 0.0
var soil_water := 0.0
## Water on its way out, until there is enough for a drop.
var dribble := 0.0
## The bubble round it, which keeps everything off it.
var afloat: Afloat
## True while this is the paper of a spell that is still going.
var spell_on := false
## Words that replace the usual description.
var note := ""
## A picture for its slot, if it isn't one of the usual things.
var picture: Texture2D
var bloomed := false
## Seconds spent next to a flame, then seconds spent burning.
var heat := 0.0
var burning := -1.0
var adrift := 0.0
## Seconds left of being wet, red-hot, or held fast by Mend.
var damp := 0.0
var hot := 0.0
var stuck := 0.0
## Seconds its water stays frozen, and seconds of frost left on it.
var frozen := 0.0
var cold := 0.0
## How the last spell that touched it was cast, which says how fast all this wears
## off.
var manner: Manner
## Where it was last picked up, and what happened there, for Keep company.
var came_from := Vector3.INF
var story := ""

var _flame: Flame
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
	linear_damp = 2.5 if id == "leaf" else 0.1
	angular_damp = 1.5
	skin = ItemModels.material()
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
		return "%d dip%s left. %s" % [dips, "" if dips == 1 else "s", facts.about]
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
	if facts.has("inside"):
		return SpellBook.SPELLS[facts.inside.spell].element
	if facts.has("spell"):
		var casts: int = facts.get("casts", 1) - facts.get("used", 0)
		return SpellBook.SPELLS[facts.spell].element + (" ×%d" % casts if facts.has("casts") else "")
	return "lit" if lit else ""


## The middle of what you see, for aiming at.
func middle() -> Vector3:
	return look.global_transform * mesh.mesh.get_aabb().get_center()


func half_size() -> float:
	return mesh.mesh.get_aabb().size.length() / 2.0


func is_seen() -> bool:
	return look.is_inside_tree()


func add_water(amount: float) -> float:
	if frozen > 0.0:
		return 0.0
	var taken := minf(amount, float(facts.litres) - litres)
	set_water(litres + taken)
	return taken


func set_water(amount: float) -> void:
	litres = maxf(amount, 0.0)
	weigh()
	var shape: Array = facts.water
	if _water == null:
		_water = _disc(1.0, Color("7fc3e8"))
	var full := litres / float(facts.litres)
	_water.visible = litres > 0.02
	_water.position.y = lerpf(shape[0], shape[2], full)
	var wide := lerpf(shape[1], shape[3], full)
	_water.scale = Vector3(wide, 1, wide)


func freeze_water() -> void:
	frozen = Matter.STAYS_FROZEN
	_paint(_water, Color("dff1fa"))


func thaw() -> void:
	frozen = 0.0
	cold = minf(cold, 0.01)
	_paint(_water, Color("7fc3e8"))


## Frost settles on it. If it is wet, it freezes to whatever it stands on.
func chill() -> void:
	cold = Matter.STAYS_FROZEN
	if litres > 0.05:
		freeze_water()
	if damp > 0.0 and is_inside_tree():
		damp = 0.01
		stuck = Matter.STAYS_FROZEN
		freeze = true


func soak() -> void:
	wet_for = Matter.SOIL_STAYS_WET
	_paint(_soil, Color("33261d"))


func dry_out() -> void:
	_paint(_soil, Color("5a4634"))


## A spell with Keep holds it as it is, and nothing else can change that.
func is_kept() -> bool:
	return manner != null and manner.is_kept()


func pace() -> float:
	return manner.pace if manner else 1.0


func light_up() -> void:
	lit = true
	_show_flame(facts.wick, facts.get("flame", 0.055) * _flare())
	skin.set_shader_parameter("glow", 0.9 if facts.has("sheltered") else 0.0)


## A stronger spell makes a larger flame.
func _flare() -> float:
	return clampf(sqrt(manner.strength), 0.7, 2.0) if manner else 1.0


func put_out() -> void:
	if is_kept():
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
	if facts.stuff == "wood":
		_show_flame(Vector3(0, mesh.mesh.get_aabb().size.y * 0.45, 0), 0.4 * _flare())
	else:
		_show_flame(Vector3(0, 0.01, 0), 0.12 * _flare())


func flame_point() -> Vector3:
	return _flame.global_position if _flame and not lit else look.global_transform * (facts.get("wick", Vector3(0, 0.05, 0)) as Vector3)


## The spell on this paper stops, and the sheet falls.
func end_spell() -> void:
	spell_on = false
	freeze = false
	sleeping = false


func wet() -> void:
	if facts.stuff in Matter.BURNS_FOR:
		damp = Matter.STAYS_DAMP
		skin.set_shader_parameter("damp", 1.0)


func heat_up() -> void:
	hot = Matter.STAYS_HOT
	skin.set_shader_parameter("heat", 0.8)


## A spell pulls it out of the ground it stood in.
func uproot() -> void:
	if facts.erase("rooted"):
		Matter.current.add_child(Shapes.clods(global_position + Vector3.UP * 0.05, Color("7d6a4c"), 14, 0.2, 3.0))
		Matter.current.puff(global_position + Vector3.UP * 0.1, Color("b8a888"), 0.3)


## Mend holds it to whatever it stands on.
func stick() -> void:
	stuck = Matter.STAYS_STUCK
	freeze = true


## Drying, cooling and coming loose.
func settle(delta: float) -> void:
	delta *= pace()
	if damp > 0.0:
		damp -= delta
		skin.set_shader_parameter("damp", clampf(damp / 20.0, 0.0, 1.0))
	if hot > 0.0:
		hot -= delta
		skin.set_shader_parameter("heat", 0.8 * clampf(hot / Matter.STAYS_HOT, 0.0, 1.0))
	if frozen > 0.0:
		frozen -= delta
		if frozen <= 0.0:
			thaw()
	if cold > 0.0:
		cold -= delta
		skin.set_shader_parameter("frost", clampf(cold / 6.0, 0.0, 1.0))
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
