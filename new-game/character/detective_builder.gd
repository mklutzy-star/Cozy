@tool
class_name DetectiveBuilder
extends RefCounted
## Models the detective and saves them as detective.scn. They face -Z.
## To change them, edit this file and run tools/rebuild_detective.gd.

const COAT := Color(0.27, 0.24, 0.21)
const CAPE := Color(0.30, 0.27, 0.23)
const TROUSERS := Color(0.17, 0.17, 0.19)
const LEATHER := Color(0.16, 0.11, 0.08)
const FELT := Color(0.13, 0.12, 0.13)
const SCARF := Color(0.42, 0.14, 0.13)
const SKIN := Color(0.72, 0.54, 0.44)
const HAIR := Color(0.20, 0.13, 0.09)
const BRASS := Color(0.62, 0.48, 0.24)

var cloth := StandardMaterial3D.new()
var tweed := ShaderMaterial.new()
var root: Node3D


static func build() -> Error:
	return DetectiveBuilder.new()._build()


func _build() -> Error:
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.roughness = 0.9
	cloth.metallic_specular = 0.2
	tweed.shader = load("res://character/coat.gdshader")
	root = Node3D.new()
	root.name = "Detective"
	root.set_script(load("res://character/detective_model.gd"))

	var body := _joint(root, "Body", Vector3(0, 0.95, 0))
	_legs(body)
	_coat(body)
	_arms(body)
	_head(_joint(body, "Head", Vector3(0, 0.56, -0.005)))

	var scene := PackedScene.new()
	var error := scene.pack(root)
	root.free()
	if error == OK:
		error = ResourceSaver.save(scene, "res://character/detective.scn", ResourceSaver.FLAG_COMPRESS)
	return error


func _legs(body: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		var label := "Left" if side < 0.0 else "Right"
		var leg := _joint(body, label + "Leg", Vector3(0.095 * side, -0.02, 0))
		var thigh := MeshKit.new()
		thigh.loft([_ring(-0.45, 0.062, 0.066), _ring(-0.25, 0.078, 0.085), _ring(-0.06, 0.075, 0.08)], 12, TROUSERS)
		_part(leg, "Thigh", thigh, cloth)
		var knee := _joint(leg, "Shin", Vector3(0, -0.45, 0))
		var shin := MeshKit.new()
		shin.loft([_ring(-0.3, 0.055, 0.06), _ring(-0.12, 0.062, 0.068), _ring(0.02, 0.062, 0.066)], 12, TROUSERS)
		shin.loft([_ring(-0.42, 0.05, 0.06, 0.005), _ring(-0.36, 0.052, 0.062), _ring(-0.22, 0.066, 0.072), _ring(-0.2, 0.066, 0.072)], 12, LEATHER)
		shin.loft([_ring(-0.48, 0.055, 0.145, -0.055), _ring(-0.455, 0.055, 0.145, -0.055),
			_ring(-0.42, 0.05, 0.12, -0.045), _ring(-0.38, 0.046, 0.07, -0.01)], 14, LEATHER)
		_part(knee, "Boot", shin, cloth)


func _coat(body: Node3D) -> void:
	var skirt := MeshKit.new()
	skirt.loft([_ring(-0.56, 0.29, 0.27, 0.02), _ring(-0.54, 0.29, 0.27, 0.02), _ring(-0.3, 0.235, 0.215, 0.01), _ring(-0.1, 0.19, 0.165),
		_ring(0.08, 0.165, 0.128), _ring(0.3, 0.19, 0.135), _ring(0.44, 0.19, 0.12), _ring(0.52, 0.1, 0.085)], 28, COAT, false)
	_part(body, "Coat", skirt, tweed)
	var cape := MeshKit.new()
	cape.loft([_ring(0.05, 0.335, 0.235, 0.015), _ring(0.07, 0.335, 0.235, 0.015), _ring(0.22, 0.30, 0.2, 0.01), _ring(0.36, 0.268, 0.17),
		_ring(0.44, 0.235, 0.145), _ring(0.505, 0.125, 0.105), _ring(0.53, 0.088, 0.085)], 28, CAPE, false)
	_part(body, "Cape", cape, tweed)
	var trim := MeshKit.new()
	trim.loft([_ring(0.475, 0.118, 0.112), _ring(0.52, 0.125, 0.12), _ring(0.575, 0.105, 0.108), _ring(0.59, 0.08, 0.085)], 18, SCARF)
	for button in 3:
		_ball(trim, Vector3(0, -0.05 - button * 0.12, -0.158 - button * 0.022), Vector3(0.013, 0.013, 0.008), BRASS)
	_part(body, "Trim", trim, cloth)


func _arms(body: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		var label := "Left" if side < 0.0 else "Right"
		var arm := _joint(body, label + "Arm", Vector3(0.18 * side, 0.4, 0))
		var upper := MeshKit.new()
		upper.loft([_ring(-0.28, 0.05, 0.054), _ring(-0.1, 0.06, 0.064), _ring(0.0, 0.055, 0.06)], 12, COAT)
		_part(arm, "Sleeve", upper, cloth)
		var elbow := _joint(arm, "Forearm", Vector3(0, -0.27, 0))
		var lower := MeshKit.new()
		lower.loft([_ring(-0.24, 0.047, 0.05), _ring(-0.225, 0.05, 0.053), _ring(0.0, 0.05, 0.054), _ring(0.03, 0.04, 0.044)], 12, COAT)
		lower.loft([_ring(-0.36, 0.018, 0.028, -0.012), _ring(-0.33, 0.026, 0.042, -0.01), _ring(-0.27, 0.028, 0.044), _ring(-0.23, 0.03, 0.034)], 10, LEATHER)
		_part(elbow, "Hand", lower, cloth)


func _head(head: Node3D) -> void:
	var kit := MeshKit.new()
	kit.loft([_ring(-0.02, 0.055, 0.06), _ring(0.07, 0.052, 0.058)], 12, SKIN)
	kit.loft([_ring(0.03, 0.03, 0.035, -0.045), _ring(0.045, 0.05, 0.062, -0.03), _ring(0.08, 0.068, 0.085, -0.015), _ring(0.13, 0.077, 0.095, -0.006),
		_ring(0.18, 0.08, 0.097), _ring(0.23, 0.07, 0.085)], 18, SKIN)
	# Hair at the back and sides, under the hat.
	kit.loft([_ring(0.06, 0.05, 0.045, 0.045), _ring(0.09, 0.074, 0.065, 0.04), _ring(0.15, 0.085, 0.078, 0.028), _ring(0.21, 0.084, 0.09, 0.012)], 18, HAIR)
	_ball(kit, Vector3(0, 0.115, -0.105), Vector3(0.013, 0.026, 0.02), SKIN)
	_ball(kit, Vector3(0, 0.07, -0.092), Vector3(0.022, 0.005, 0.008), Color(0.55, 0.33, 0.29))
	for side: float in [-1.0, 1.0]:
		_ball(kit, Vector3(0.031 * side, 0.133, -0.088), Vector3(0.011, 0.007, 0.007), Color(0.10, 0.08, 0.07))
		_ball(kit, Vector3(0.032 * side, 0.152, -0.09), Vector3(0.019, 0.005, 0.008), HAIR)
		_ball(kit, Vector3(0.081 * side, 0.12, 0.0), Vector3(0.012, 0.027, 0.018), SKIN)
	# Bowler hat.
	kit.loft([_ring(0.176, 0.128, 0.148), _ring(0.171, 0.136, 0.156), _ring(0.178, 0.138, 0.158), _ring(0.186, 0.128, 0.148), _ring(0.186, 0.094, 0.112),
		_ring(0.225, 0.096, 0.113), _ring(0.265, 0.09, 0.106), _ring(0.295, 0.068, 0.082), _ring(0.31, 0.034, 0.042)], 24, FELT)
	kit.loft([_ring(0.187, 0.097, 0.115), _ring(0.19, 0.099, 0.116), _ring(0.212, 0.099, 0.116), _ring(0.214, 0.096, 0.113)], 24, SCARF.darkened(0.35))
	_part(head, "Face", kit, cloth)


func _ring(y: float, width: float, depth: float, z := 0.0) -> Array:
	return [Vector3(0, y, z), width, depth]


func _ball(kit: MeshKit, centre: Vector3, size: Vector3, color: Color) -> void:
	var rings := []
	for n in 7:
		var tilt := lerpf(0.15, PI - 0.15, n / 6.0)
		rings.append([centre + Vector3(0, -cos(tilt) * size.y, 0), sin(tilt) * size.x, sin(tilt) * size.z])
	kit.loft(rings, 10, color)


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
