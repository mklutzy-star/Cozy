class_name SpellEffects
extends RefCounted
## Sends each spell to its element, and keeps what the elements share. The look
## is a few flat, hard-edged colours, big pixels and short, quick movements.


static func cast(spell: String, sign_name: String, power: int, target: Dictionary, caster: SpellCaster, sheet: Thing, hand: Vector3) -> void:
	var things: Array[Thing] = []
	for thing: Thing in target.things:
		if is_instance_valid(thing) and thing.is_inside_tree():
			things.append(thing)
	if things.is_empty() and target.things:
		# It was taken or burnt up while the paper burned.
		if sheet:
			sheet.end_spell()
		return
	var thing: Thing = things[0] if things else null
	match spell:
		"fire":
			FireSpells.cast(sign_name, power, target, thing, caster, hand)
		"water":
			WaterSpells.cast(sign_name, power, target, thing, caster, hand)
		"earth":
			EarthSpells.cast(sign_name, power, target, things, caster)
		"wind":
			WindSpells.cast(sign_name, power, target, caster)
		"spirit":
			SpiritSpells.cast(sign_name, power, target, thing, caster, sheet)
		"barrier":
			BarrierSpells.cast(sign_name, power, target, thing, caster, sheet)
		"nature":
			NatureSpells.cast(sign_name, power, target, thing, caster, sheet)


## Fire or water thrown in a straight line.
static func bolt(spell: String, power: int, target: Dictionary, hand: Vector3, caster: SpellCaster) -> void:
	var thrown := Bolt.new()
	thrown.spell = spell
	thrown.power = power
	thrown.way = (target.at - hand).normalized()
	thrown.position = hand + thrown.way * 0.15
	caster.add_child(thrown)


## Starts the clock on a spell. With a sheet, it lasts as long as its paper does.
static func last(spell: String, sign_name: String, seconds: float, caster: SpellCaster, sheet: Thing = null, fades_over := 3.0) -> LastingSpell:
	var going := LastingSpell.new()
	going.spell = spell
	going.sign_name = sign_name
	going.lasts = seconds
	going.fades_over = fades_over
	if sheet:
		going.sheet = sheet
		going.skin = sheet.skin
	caster.add_child(going)
	return going


static func buildings(caster: SpellCaster) -> Array[Node]:
	var all: Array[Node] = []
	for part: String in ["Town", "ChurchGrounds", "Castle", "DetectivesHouse"]:
		all.append(caster.get_node("../" + part))
	return all


## Paint to match whatever is underfoot, indoors or out.
static func floor_skin(at: Vector3, caster: SpellCaster) -> Material:
	var under := Matter.current.ray(at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.5, Matter.GROUND)
	if under and under.collider != Matter.current.ground_body():
		var skin := Surface.matching(buildings(caster), PackedVector3Array([at]), Vector3.UP)
		if skin:
			return skin
	return Matter.current.raised_ground()


static func float_to(sheet: Thing, place: Transform3D, caster: SpellCaster) -> void:
	var from := sheet.global_transform
	var fly := caster.create_tween()
	fly.tween_method(func(t: float) -> void:
		if is_instance_valid(sheet) and sheet.spell_on:
			sheet.global_transform = from.interpolate_with(place, t), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)


static func ribbon(sides: Array[PackedVector3Array], color: Color) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	Shapes.strip(sides[0], sides[1], tool)
	return drawn(tool.commit(), color)


static func drawn(mesh: Mesh, color: Color) -> MeshInstance3D:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/ribbon.gdshader")
	skin.set_shader_parameter("color", color)
	skin.set_shader_parameter("head", 0.0)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part
