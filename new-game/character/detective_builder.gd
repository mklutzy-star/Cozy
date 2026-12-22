@tool
class_name DetectiveBuilder
extends RefCounted
## Models the detective and saves them as detective.scn. They face -Z.
## The style follows PlayStation 2 anime games: a large head on a slim body,
## a painted face, chunky locks of hair and flat colours.
## To change them, edit this file and run tools/rebuild_detective.gd.

const COAT := Color(0.24, 0.28, 0.37)
const COAT_LOW := Color(0.17, 0.20, 0.29)
const CAPE := Color(0.29, 0.34, 0.44)
const LINING := Color(0.40, 0.45, 0.55)
const WAISTCOAT := Color(0.50, 0.42, 0.33)
const SHIRT := Color(0.88, 0.89, 0.90)
const TIE := Color(0.60, 0.13, 0.17)
const TROUSERS := Color(0.17, 0.18, 0.23)
const LEATHER := Color(0.21, 0.13, 0.10)
const FELT := Color(0.18, 0.20, 0.26)
const SKIN := Color(0.95, 0.77, 0.67)
const SKIN_LOW := Color(0.80, 0.62, 0.56)
const HAIR := Color(0.40, 0.31, 0.28)
const HAIR_LOW := Color(0.25, 0.19, 0.19)
const BRASS := Color(0.78, 0.64, 0.34)
const INK := Color(0.13, 0.09, 0.11)
const EYE := Color(0.36, 0.52, 0.56)

var toon := ShaderMaterial.new()
var root: Node3D


static func build() -> Error:
	return DetectiveBuilder.new()._build()


func _build() -> Error:
	toon.shader = load("res://character/toon.gdshader")
	root = Node3D.new()
	root.name = "Detective"
	root.set_script(load("res://character/detective_model.gd"))

	var body := _joint(root, "Body", Vector3(0, 0.8, 0))
	_legs(body)
	_torso(body)
	_coat(body)
	_arms(body)
	_head(_joint(body, "Head", Vector3(0, 0.475, -0.005)))

	var scene := PackedScene.new()
	var error := scene.pack(root)
	root.free()
	if error == OK:
		error = ResourceSaver.save(scene, "res://character/detective.scn", ResourceSaver.FLAG_COMPRESS)
	return error


func _legs(body: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		var label := "Left" if side < 0.0 else "Right"
		var leg := _joint(body, label + "Leg", Vector3(0.06 * side, -0.02, 0))
		var thigh := MeshKit.new()
		thigh.loft([_ring(-0.39, 0.045, 0.047), _ring(-0.2, 0.054, 0.058), _ring(-0.03, 0.06, 0.066)], 8, TROUSERS)
		_part(leg, "Thigh", thigh, toon)
		var knee := _joint(leg, "Shin", Vector3(0, -0.38, 0))
		var shin := MeshKit.new()
		shin.loft([_ring(-0.335, 0.05, 0.055), _ring(-0.2, 0.044, 0.05), _ring(0.0, 0.046, 0.048), _ring(0.03, 0.036, 0.038)], 8,
			TROUSERS, true, TROUSERS.darkened(0.15))
		shin.loft([_ring(-0.4, 0.045, 0.13, -0.01, 0.06), _ring(-0.375, 0.047, 0.132, -0.01, 0.062), _ring(-0.35, 0.042, 0.09, -0.005, 0.056),
			_ring(-0.31, 0.034, 0.04, 0.0, 0.04)], 10, LEATHER.lightened(0.08), true, LEATHER)
		_part(knee, "Shoe", shin, toon)


func _torso(body: Node3D) -> void:
	var kit := MeshKit.new()
	kit.loft([_ring(-0.09, 0.075, 0.066), _ring(-0.03, 0.112, 0.08), _ring(0.06, 0.106, 0.076)], 12, TROUSERS)
	kit.loft([_ring(0.02, 0.107, 0.08), _ring(0.1, 0.1, 0.075), _ring(0.24, 0.118, 0.088), _ring(0.36, 0.118, 0.082), _ring(0.43, 0.075, 0.06)], 12,
		WAISTCOAT, true, WAISTCOAT.darkened(0.2))
	kit.loft([_ring(0.4, 0.05, 0.05), _ring(0.52, 0.043, 0.045, -0.004)], 10, SKIN_LOW)
	# Shirt front, wing collar and tie.
	kit.strand([Vector3(0, 0.45, -0.052), Vector3(0, 0.38, -0.082), Vector3(0, 0.25, -0.088)], [0.05, 0.045, 0.004], Vector3.FORWARD, SHIRT)
	kit.open_loft([_ring(0.43, 0.06, 0.06, 0.0, 0.058) + [0.25], _ring(0.485, 0.055, 0.06, -0.002, 0.055) + [0.4]], 12, SHIRT)
	kit.strand([Vector3(0, 0.452, -0.066), Vector3(0, 0.43, -0.078), Vector3(0, 0.36, -0.1), Vector3(0, 0.25, -0.1)], [0.016, 0.011, 0.021, 0.012],
		Vector3.FORWARD, TIE, TIE.darkened(0.25))
	for button in 3:
		_ball(kit, Vector3(0, 0.2 - button * 0.055, -0.088 + button * 0.005), Vector3(0.007, 0.007, 0.005), BRASS)
	_part(body, "Torso", kit, toon)


func _coat(body: Node3D) -> void:
	var cloth: ShaderMaterial = toon.duplicate()
	cloth.set_shader_parameter("hem_start", 0.02)
	var coat := MeshKit.new()
	coat.open_loft([_ring(-0.42, 0.2, 0.15, 0.02, 0.18) + [0.62], _ring(-0.22, 0.165, 0.128, 0.012, 0.145) + [0.48], _ring(-0.04, 0.132, 0.1, 0.004, 0.106) + [0.3],
		_ring(0.09, 0.114, 0.088, 0.0, 0.088) + [0.24], _ring(0.24, 0.134, 0.1, 0.0, 0.098) + [0.38], _ring(0.36, 0.142, 0.094, 0.002, 0.096) + [0.55],
		_ring(0.42, 0.115, 0.078, 0.004, 0.084) + [0.6], _ring(0.465, 0.068, 0.062, 0.004, 0.066) + [0.55]], 20, COAT, COAT_LOW)
	for side: float in [-1.0, 1.0]:
		coat.strand([Vector3(0.036 * side, 0.45, -0.066), Vector3(0.062 * side, 0.37, -0.098), Vector3(0.048 * side, 0.26, -0.106), Vector3(0.022 * side, 0.11, -0.094)],
			[0.012, 0.028, 0.022, 0.004], Vector3.FORWARD, LINING, COAT)
	# A half-belt with two buttons across the back.
	for side: float in [-1.0, 1.0]:
		_ball(coat, Vector3(0.04 * side, 0.09, 0.09), Vector3(0.009, 0.009, 0.006), BRASS)
	_part(body, "Coat", coat, cloth)

	var cape := MeshKit.new()
	cape.open_loft([_ring(0.17, 0.226, 0.138, 0.012, 0.16) + [0.7], _ring(0.29, 0.207, 0.124, 0.008, 0.136) + [0.66], _ring(0.375, 0.186, 0.11, 0.006, 0.112) + [0.62],
		_ring(0.43, 0.138, 0.09, 0.004, 0.094) + [0.6], _ring(0.47, 0.073, 0.066, 0.004, 0.07) + [0.55]], 20, CAPE, CAPE.darkened(0.22))
	# Turned-up collar.
	cape.open_loft([_ring(0.45, 0.078, 0.068, 0.004, 0.074) + [0.6], _ring(0.535, 0.092, 0.07, 0.008, 0.088) + [0.95]], 14, LINING, CAPE)
	_part(body, "Cape", cape, toon)


func _arms(body: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		var label := "Left" if side < 0.0 else "Right"
		var arm := _joint(body, label + "Arm", Vector3(0.138 * side, 0.375, 0))
		var upper := MeshKit.new()
		upper.loft([_ring(-0.22, 0.036, 0.039), _ring(-0.1, 0.041, 0.045), _ring(-0.02, 0.038, 0.04), _ring(0.0, 0.022, 0.024)], 8, COAT, true, COAT_LOW)
		_part(arm, "Sleeve", upper, toon)
		var elbow := _joint(arm, "Forearm", Vector3(0, -0.21, 0))
		var lower := MeshKit.new()
		lower.loft([_ring(-0.19, 0.041, 0.044), _ring(-0.13, 0.038, 0.041), _ring(0.0, 0.036, 0.039), _ring(0.025, 0.026, 0.028)], 8, COAT, true, COAT_LOW)
		lower.loft([_ring(-0.205, 0.034, 0.037), _ring(-0.185, 0.034, 0.037)], 8, SHIRT)
		# A simple mitten hand with a separate thumb.
		lower.loft([_ring(-0.305, 0.012, 0.02, -0.012), _ring(-0.275, 0.018, 0.032, -0.008), _ring(-0.235, 0.019, 0.034, -0.003), _ring(-0.2, 0.018, 0.022)], 8, SKIN, true, SKIN_LOW)
		lower.strand([Vector3(-0.006 * side, -0.215, -0.026), Vector3(-0.012 * side, -0.24, -0.046), Vector3(-0.012 * side, -0.268, -0.05)], [0.012, 0.011, 0.005],
			Vector3(-side, 0, 0), SKIN, SKIN_LOW)
		_part(elbow, "Hand", lower, toon)


func _head(head: Node3D) -> void:
	var skin: ShaderMaterial = toon.duplicate()
	skin.set_shader_parameter("face", _face_texture())
	skin.set_shader_parameter("has_face", true)
	skin.set_shader_parameter("shadow_depth", 0.62)
	skin.set_shader_parameter("brightness", 0.74)
	var face := MeshKit.new()
	face.loft([_ring(0.043, 0.012, 0.018, -0.066, 0.03), _ring(0.056, 0.034, 0.042, -0.05, 0.05), _ring(0.08, 0.062, 0.068, -0.03, 0.065), _ring(0.112, 0.086, 0.088, -0.014, 0.085),
		_ring(0.15, 0.1, 0.099, -0.004, 0.1), _ring(0.19, 0.106, 0.105, 0.0, 0.11), _ring(0.24, 0.105, 0.104, 0.002, 0.114), _ring(0.29, 0.085, 0.085, 0.004, 0.095)], 24, SKIN)
	_part(head, "Face", face, skin)

	var kit := MeshKit.new()
	kit.strand([Vector3(0, 0.135, -0.1), Vector3(0, 0.116, -0.114), Vector3(0, 0.11, -0.1)], [0.003, 0.008, 0.004], Vector3.FORWARD, SKIN)
	for side: float in [-1.0, 1.0]:
		_ball(kit, Vector3(0.106 * side, 0.142, 0.008), Vector3(0.011, 0.03, 0.02), SKIN_LOW)
	_hair(kit)
	_part(head, "Hair", kit, toon)

	var hat := MeshKit.new()
	hat.loft([_ring(0.0, 0.128, 0.132, 0.0, 0.136), _ring(-0.006, 0.152, 0.158, 0.0, 0.162), _ring(0.004, 0.158, 0.164, 0.0, 0.168), _ring(0.01, 0.15, 0.156, 0.0, 0.16),
		_ring(0.007, 0.113, 0.115, 0.0, 0.122)], 22, FELT.lightened(0.1), false, FELT)
	hat.loft([_ring(0.0, 0.117, 0.119, 0.0, 0.126), _ring(0.035, 0.115, 0.117, 0.0, 0.124)], 22, TIE.darkened(0.2), false)
	hat.loft([_ring(0.034, 0.112, 0.114, 0.0, 0.121), _ring(0.075, 0.11, 0.112, 0.0, 0.118), _ring(0.11, 0.092, 0.094, 0.0, 0.1), _ring(0.13, 0.058, 0.06, 0.0, 0.064),
		_ring(0.137, 0.02, 0.02)], 22, FELT.lightened(0.1), true, FELT)
	var tilt := _joint(head, "Hat", Vector3(0, 0.252, 0.006))
	tilt.rotation = Vector3(0.1, 0, 0.07)
	_part(tilt, "Bowler", hat, toon)


func _hair(kit: MeshKit) -> void:
	# A cap of hair behind the face, then loose locks over it.
	kit.loft([_ring(0.07, 0.07, 0.0, 0.03, 0.062), _ring(0.12, 0.103, 0.0, 0.02, 0.092), _ring(0.18, 0.116, 0.01, 0.01, 0.116), _ring(0.25, 0.108, 0.09, 0.004, 0.114)], 18, HAIR, true, HAIR_LOW)
	# Fringe, swept to one side.
	for lock: Array in [
		[-0.088, -0.078, -0.1, 0.15, 0.021], [-0.058, -0.1, -0.082, 0.178, 0.023], [-0.026, -0.112, -0.058, 0.186, 0.023],
		[0.006, -0.114, -0.022, 0.172, 0.024], [0.036, -0.11, 0.02, 0.19, 0.022], [0.064, -0.096, 0.066, 0.178, 0.023], [0.09, -0.074, 0.101, 0.146, 0.02],
	]:
		var top := Vector3(lock[0], 0.268, lock[1] + 0.012)
		var tip := Vector3(lock[2], lock[3], lock[1] - 0.006)
		var out := Vector3(lock[0], 0, lock[1]).normalized()
		var middle := top.lerp(tip, 0.5) + out * 0.014 + Vector3(0.008, 0, 0)
		kit.strand([top, middle, tip], [lock[4] * 0.9, lock[4], 0.001], out, HAIR, HAIR_LOW)
	# Side locks in front of the ears, then the back of the neck.
	for side: float in [-1.0, 1.0]:
		kit.strand([Vector3(0.106 * side, 0.25, -0.045), Vector3(0.12 * side, 0.18, -0.045), Vector3(0.106 * side, 0.092, -0.052)], [0.022, 0.024, 0.001],
			Vector3(side, 0, -0.3).normalized(), HAIR, HAIR_LOW)
	for n in 7:
		var angle := lerpf(0.12, PI - 0.12, n / 6.0)
		var out := Vector3(cos(angle), 0, sin(angle))
		var root_point := out * 0.1 + Vector3(0, 0.2, 0.01)
		var drop := 0.045 if n % 2 == 0 else 0.065
		kit.strand([root_point, out * 0.109 + Vector3(0, 0.12, 0.012), out * 0.112 + Vector3(0, drop, 0.018)], [0.03, 0.036, 0.001], out, HAIR, HAIR_LOW)


## Paints the face at 256 x 256, the usual size for a character in that era.
func _face_texture() -> ImageTexture:
	const N := 256
	var image := Image.create_empty(N * 2, N * 2, false, Image.FORMAT_RGBA8)
	for y in N * 2:
		for x in N * 2:
			var p := Vector2((x + 0.5) / (N * 2) - 0.5, 1.0 - (y + 0.5) / (N * 2)) * 0.22 + Vector2(0, 0.04)
			image.set_pixel(x, y, _face_color(p))
	image.resize(N, N, Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(image)


func _face_color(p: Vector2) -> Color:
	var color := SKIN
	color = color.lerp(SKIN_LOW, 0.55 * smoothstep(0.2, 0.235, p.y)) # shade under the hat
	# Mouth and the shadow under the lip and nose.
	var mouth := absf(p.y - 0.0815 - 6.0 * p.x * p.x)
	if absf(p.x) < 0.015 and mouth < 0.0013 * (1.0 - pow(absf(p.x) / 0.015, 3.0)) + 0.0002:
		color = Color(0.52, 0.27, 0.27)
	if Vector2(p.x / 0.008, (p.y - 0.0735) / 0.0022).length() < 1.0:
		color = SKIN_LOW
	if Vector2((p.x - 0.003) / 0.005, (p.y - 0.1055) / 0.0022).length() < 1.0:
		color = SKIN_LOW.darkened(0.12)

	var side := signf(p.x)
	# In eye units: u grows towards the ear, v grows upwards.
	var u := (absf(p.x) - 0.047) / 0.022
	var v := (p.y - 0.15) / 0.0185
	var lid := 0.8 * (1.0 - pow(absf(u), 2.6)) + 0.1 * u
	var floor_line := -0.8 * (1.0 - pow(absf(u), 2.2)) + 0.16 * u
	if absf(u) < 1.0 and v < lid and v > floor_line:
		color = Color(0.93, 0.94, 0.96).lerp(Color(0.70, 0.73, 0.80), smoothstep(0.1, 0.7, v))
		var iris := Vector2((u + 0.04) / 0.52, (v - 0.02) / 0.86)
		if iris.length() < 1.0:
			color = EYE.lightened(0.25).lerp(EYE.darkened(0.55), smoothstep(-0.7, 0.6, v))
			if iris.length() > 0.86:
				color = EYE.darkened(0.7)
			if Vector2((u + 0.04) / 0.22, (v - 0.05) / 0.42).length() < 1.0:
				color = INK
			if Vector2((u + 0.04 + 0.2 * side) / 0.15, (v - 0.4) / 0.2).length() < 1.0:
				color = Color.WHITE
	# Upper lashes: a heavy stroke, thicker towards the ear.
	var stroke := lerpf(0.13, 0.34, clampf(u * 0.5 + 0.5, 0.0, 1.0)) * (1.0 - smoothstep(0.95, 1.22, absf(u)))
	if absf(u) < 1.22:
		var line := 0.8 * (1.0 - pow(minf(absf(u), 1.0), 2.6)) + 0.1 * u - maxf(absf(u) - 1.0, 0.0) * 0.6
		if v > line - 0.05 and v < line + stroke:
			color = INK
	# Lower lid, drawn only near the ear.
	if u > 0.1 and u < 0.95 and absf(v - floor_line) < 0.055:
		color = INK.lightened(0.25)
	# Crease above the eye.
	if absf(u) < 0.85 and absf(v - lid - 0.5) < 0.035:
		color = SKIN_LOW.darkened(0.2)
	# Eyebrow: straight and a little stern.
	var brow := 1.75 + 0.16 * u - 0.22 * u * u
	if u > -1.05 and u < 1.25 and absf(v - brow) < 0.13 * (1.0 - smoothstep(0.1, 1.25, u)) + 0.04:
		color = HAIR_LOW
	return color


func _ring(y: float, width: float, front: float, z := 0.0, back := front) -> Array:
	return [Vector3(0, y, z), width, front, back]


func _ball(kit: MeshKit, centre: Vector3, size: Vector3, color: Color) -> void:
	var rings := []
	for n in 5:
		var tilt := lerpf(0.2, PI - 0.2, n / 4.0)
		rings.append([centre + Vector3(0, -cos(tilt) * size.y, 0), sin(tilt) * size.x, sin(tilt) * size.z])
	kit.loft(rings, 8, color)


func _joint(parent: Node3D, label: String, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.name = label
	joint.position = at
	parent.add_child(joint)
	joint.owner = root
	return joint


func _part(parent: Node3D, label: String, kit: MeshKit, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = kit.commit(null, material)
	parent.add_child(part)
	part.owner = root
