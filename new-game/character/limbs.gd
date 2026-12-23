class_name Limbs
extends RefCounted
## Bends an arm or a leg so that its end gets to a place. Both have two parts, and the angle
## between them follows from how far away that place is, by the law of cosines.

## Which way the first part lies: it hangs down its own Y, and bends about its X.
var first := Basis.IDENTITY
## How far the second part is bent.
var bent := 0.0
## Where the elbow or the knee is, and where the end gets to. That is short of the place if
## the limb is.
var joint := Vector3.ZERO
var end := Vector3.ZERO


## `from` is the shoulder or the hip. The joint goes out towards `aside`, and `folds` is 1
## for an elbow, which folds forward, and -1 for a knee, which folds back.
static func reach(from: Vector3, to: Vector3, long: Vector2, aside: Vector3, folds := 1.0) -> Limbs:
	var limb := Limbs.new()
	var way := to - from
	var far := clampf(way.length(), absf(long.x - long.y) + 0.03, long.x + long.y - 0.001)
	way = way.normalized() if way.length() > 0.001 else Vector3.DOWN
	var out := (aside - way * aside.dot(way)).normalized()
	if out == Vector3.ZERO:
		out = way.cross(Vector3.RIGHT).normalized()
	var along := (long.x * long.x - long.y * long.y + far * far) / (2.0 * far)
	limb.joint = from + way * along + out * sqrt(maxf(long.x * long.x - along * along, 0.0))
	limb.end = from + way * far
	var upper := (limb.joint - from).normalized()
	var lower := (limb.end - limb.joint).normalized()
	var over := (lower - upper * lower.dot(upper)).normalized()
	limb.first.y = -upper
	limb.first.z = -over * folds
	limb.first.x = limb.first.y.cross(limb.first.z)
	limb.bent = upper.angle_to(lower) * folds
	return limb


## Which way the second part lies.
func second() -> Basis:
	return first * Basis(Vector3.RIGHT, bent)
