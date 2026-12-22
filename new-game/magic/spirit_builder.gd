class_name SpiritBuilder
extends RefCounted
## A plain, faceless figure in one of the poses that Furnishings knows: "stand", "sit",
## "kneel" or "lie". They face -Z. One that lies stands here, and is laid down later.

## Where the hips are for each, in metres above what their feet or knees are on. Those who
## sit do it on something this high.
const HIPS := {"stand": 0.86, "lie": 0.86, "sit": 0.5, "kneel": 0.5}
const SEAT := 0.41

static var _made: Dictionary[String, ArrayMesh] = {}


## With a skirt and a veil, or with legs and a hat.
static func build(pose: String, skirt: bool) -> ArrayMesh:
	var key := pose + str(skirt)
	if not _made.has(key):
		_made[key] = _build(pose, skirt)
	return _made[key]


static func _build(pose: String, skirt: bool) -> ArrayMesh:
	var kit := MeshKit.new()
	var white := Color.WHITE
	var hip: float = HIPS[pose]
	var wide := 0.9 if skirt else 1.0
	match pose:
		"sit":
			for side: float in [-1.0, 1.0]:
				kit.tube([Vector3(0.09 * side, hip, 0.02), Vector3(0.1 * side, hip + 0.01, -0.2), Vector3(0.1 * side, hip - 0.03, -0.38), Vector3(0.1 * side, 0.25, -0.4), Vector3(0.1 * side, 0.02, -0.4)],
					[0.085, 0.085, 0.07, 0.05, 0.045], 8, white)
			if skirt:
				kit.loft([_ring(0.05, 0.24, 0.16, -0.36), _ring(0.3, 0.2, 0.14, -0.33), _ring(hip - 0.02, 0.17, 0.2, -0.2), _ring(hip + 0.06, 0.13, 0.12, -0.05)], 12, white)
		"kneel":
			if skirt:
				kit.loft([_ring(0.02, 0.2, 0.12, 0.0, 0.46), _ring(0.2, 0.18, 0.12, 0.0, 0.26), _ring(hip, 0.13, 0.11)], 12, white)
			else:
				for side: float in [-1.0, 1.0]:
					kit.tube([Vector3(0.09 * side, hip, 0), Vector3(0.1 * side, 0.09, -0.02), Vector3(0.1 * side, 0.06, 0.2), Vector3(0.1 * side, 0.05, 0.42)], [0.09, 0.075, 0.055, 0.045], 8, white)
		_:
			if skirt:
				kit.loft([_ring(0.02, 0.27, 0.25), _ring(0.4, 0.21, 0.19), _ring(hip, 0.13, 0.11)], 12, white)
			else:
				for side: float in [-1.0, 1.0]:
					kit.tube([Vector3(0.09 * side, hip, 0), Vector3(0.1 * side, 0.45, -0.01), Vector3(0.1 * side, 0.02, 0)], [0.09, 0.065, 0.05], 8, white)
	kit.loft([_ring(hip - 0.07, 0.16 * wide, 0.12), _ring(hip + 0.12, 0.135 * wide, 0.1), _ring(hip + 0.34, 0.185 * wide, 0.12), _ring(hip + 0.45, 0.2 * wide, 0.1), _ring(hip + 0.51, 0.13 * wide, 0.075), _ring(hip + 0.55, 0.055, 0.055), _ring(hip + 0.61, 0.05, 0.05)], 12, white)
	kit.loft([_ring(hip + 0.58, 0.04, 0.075, -0.01, 0.045), _ring(hip + 0.63, 0.078, 0.1), _ring(hip + 0.72, 0.098, 0.108), _ring(hip + 0.8, 0.085, 0.09), _ring(hip + 0.85, 0.035, 0.035)], 12, white)
	if skirt:
		# A veil that falls to the shoulders.
		kit.loft([_ring(hip + 0.33, 0.215, 0.0, 0.07, 0.13), _ring(hip + 0.48, 0.205, 0.0, 0.05, 0.12), _ring(hip + 0.6, 0.14, 0.0, 0.04, 0.12), _ring(hip + 0.74, 0.122, 0.085, 0.02, 0.13), _ring(hip + 0.86, 0.075, 0.07, 0.02, 0.09), _ring(hip + 0.89, 0.02, 0.02, 0.02, 0.03)], 12, white)
	elif pose != "lie":
		kit.loft([_ring(hip + 0.79, 0.15, 0.17, 0.0, 0.15), _ring(hip + 0.81, 0.15, 0.17, 0.0, 0.15), _ring(hip + 0.83, 0.1, 0.105), _ring(hip + 0.93, 0.095, 0.1)], 12, white)
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(0.185 * side * wide, hip + 0.44, 0)
		var elbow := Vector3(0.24 * side * wide, hip + 0.17, -0.02)
		var hand := Vector3(0.2 * side, hip - 0.06, -0.06)
		match pose:
			"sit":
				hand = Vector3(0.09 * side, hip + 0.1, -0.24)
			"kneel":
				# Together, in front of the chest.
				elbow = Vector3(0.18 * side * wide, hip + 0.2, -0.12)
				hand = Vector3(0.02 * side, hip + 0.4, -0.27)
			"lie":
				hand = Vector3(0.05 * side, hip + 0.14, -0.13)
		kit.tube([shoulder, elbow, hand], [0.055, 0.045, 0.035], 8, white)
	return kit.commit(null, null)


static func _ring(y: float, width: float, front: float, z := 0.0, back := front) -> Array:
	return [Vector3(0, y, z), width, front, back]
