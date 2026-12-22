class_name SpiritBuilder
extends RefCounted
## A plain, faceless figure, sitting or standing. They face -Z.


static func build(seated: bool, bonnet: bool) -> ArrayMesh:
	var kit := MeshKit.new()
	var white := Color.WHITE
	var hip := 0.5 if seated else 0.86
	var wide := 0.9 if bonnet else 1.0
	if seated:
		for side: float in [-1.0, 1.0]:
			kit.tube([Vector3(0.09 * side, hip, 0.02), Vector3(0.1 * side, hip + 0.01, -0.2), Vector3(0.1 * side, hip - 0.03, -0.38), Vector3(0.1 * side, 0.25, -0.4), Vector3(0.1 * side, 0.02, -0.4)],
				[0.085, 0.085, 0.07, 0.05, 0.045], 8, white)
	elif bonnet:
		kit.loft([_ring(0.02, 0.27, 0.25), _ring(0.4, 0.21, 0.19), _ring(hip, 0.13, 0.11)], 12, white)
	else:
		for side: float in [-1.0, 1.0]:
			kit.tube([Vector3(0.09 * side, hip, 0), Vector3(0.1 * side, 0.45, -0.01), Vector3(0.1 * side, 0.02, 0)], [0.09, 0.065, 0.05], 8, white)
	kit.loft([_ring(hip - 0.07, 0.15 * wide, 0.12), _ring(hip + 0.15, 0.13 * wide, 0.1), _ring(hip + 0.38, 0.17 * wide, 0.11), _ring(hip + 0.52, 0.09, 0.07), _ring(hip + 0.6, 0.05, 0.05)], 12, white)
	kit.loft([_ring(hip + 0.57, 0.045, 0.05), _ring(hip + 0.64, 0.085, 0.09), _ring(hip + 0.73, 0.1, 0.105), _ring(hip + 0.81, 0.08, 0.085), _ring(hip + 0.85, 0.03, 0.03)], 12, white)
	if bonnet:
		kit.loft([_ring(hip + 0.62, 0.1, 0.02, 0.03, 0.11), _ring(hip + 0.74, 0.125, 0.09, 0.02, 0.13), _ring(hip + 0.87, 0.08, 0.08, 0.02, 0.09)], 12, white)
	else:
		kit.loft([_ring(hip + 0.79, 0.11, 0.17, 0.0, 0.11), _ring(hip + 0.82, 0.115, 0.12), _ring(hip + 0.89, 0.09, 0.09)], 12, white)
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(0.17 * side * wide, hip + 0.42, 0)
		var elbow := Vector3(0.21 * side * wide, hip + 0.17, -0.02)
		var hand := Vector3(0.09 * side, hip + 0.1, -0.24) if seated else Vector3(0.2 * side, hip - 0.06, -0.06)
		kit.tube([shoulder, elbow, hand], [0.055, 0.045, 0.035], 8, white)
	return kit.commit(null, null)


static func _ring(y: float, width: float, front: float, z := 0.0, back := front) -> Array:
	return [Vector3(0, y, z), width, front, back]
