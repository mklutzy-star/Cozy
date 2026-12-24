class_name FightPose
extends RefCounted
## How the detective stands and holds a weapon at one moment. Places are in metres from
## the ground between their feet: x to the right, y up, and z behind them. Angles are in
## degrees. What a weapon does is a row of these, and FightMove goes from one to the next.

## Where the hand is that carries the weapon.
var at := Vector3(0.2, 0.9, -0.15)
## Which way the weapon points: how far the plane it swings in is tipped to the left, how
## far round to the left it points, how high (90 is straight up), and how it is rolled.
## Unrolled, a level blade has its edge down. 90 turns the edge to the left, for a blow
## from the right, and -90 to the right.
var aim := Vector4(0, 0, 45, 0)
## The body: turned to the left, leaning forward, leaning to the right, and how much lower
## the hips are, in metres.
var body := Vector4.ZERO
## Where the feet are: x, z, and how far each is turned to the left.
var left := Vector3(-0.09, 0.0, 8)
var right := Vector3(0.09, 0.0, -8)
## Where on the weapon the first hand is.
var by := Vector3.ZERO
## Where the other hand is while it is free, and where on the weapon while it isn't, seen
## from the first hand. `both` goes from 0 for free to 1 for on the weapon.
var off := Vector3(-0.24, 0.72, 0.0)
var on := Vector3(0, -0.12, 0)
var both := 0.0
## How high the elbows are, first of the arm with the weapon: 0 hangs, 1 is level.
var elbows := Vector2.ZERO
## How far the weapon's own parts have moved. Each weapon has its own, see WeaponInHand.
var works := Vector3.ZERO
## How far all of them has turned to the left, feet and all.
var spin := 0.0
## Which way the weapon points, from `aim`.
var turn := Quaternion.IDENTITY


func copy() -> FightPose:
	var made := FightPose.new()
	made.mix(self, 1.0)
	return made


## Takes what a move says about this moment. What it doesn't say stays as it is.
func read(words: Dictionary) -> FightPose:
	for word: String in words:
		if word in self:
			set(word, words[word])
	turn = pointing(aim)
	return self


## Which way a weapon points, for the four angles in `aim`.
static func pointing(angles: Vector4) -> Quaternion:
	return (Quaternion(Vector3.BACK, deg_to_rad(angles.x)) * Quaternion(Vector3.UP, deg_to_rad(angles.y))
			* Quaternion(Vector3.RIGHT, deg_to_rad(angles.z - 90.0)) * Quaternion(Vector3.UP, deg_to_rad(angles.w)))


## Goes some of the way to another pose.
func mix(to: FightPose, share: float) -> void:
	at = at.lerp(to.at, share)
	aim = to.aim
	body = body.lerp(to.body, share)
	left = left.lerp(to.left, share)
	right = right.lerp(to.right, share)
	by = by.lerp(to.by, share)
	off = off.lerp(to.off, share)
	on = on.lerp(to.on, share)
	both = lerpf(both, to.both, share)
	elbows = elbows.lerp(to.elbows, share)
	works = works.lerp(to.works, share)
	spin = lerpf(spin, to.spin, share)
	turn = turn.slerp(to.turn, share)


## Follows a smooth curve through four poses, `share` of the way between the middle two.
func curve(before: FightPose, from: FightPose, to: FightPose, after: FightPose, share: float) -> void:
	at = from.at.cubic_interpolate(to.at, before.at, after.at, share)
	aim = from.aim.cubic_interpolate(to.aim, before.aim, after.aim, share)
	body = from.body.cubic_interpolate(to.body, before.body, after.body, share)
	left = from.left.cubic_interpolate(to.left, before.left, after.left, share)
	right = from.right.cubic_interpolate(to.right, before.right, after.right, share)
	off = from.off.cubic_interpolate(to.off, before.off, after.off, share)
	spin = cubic_interpolate(from.spin, to.spin, before.spin, after.spin, share)
	# These would look wrong if they went past where they are going.
	by = from.by.lerp(to.by, share)
	on = from.on.lerp(to.on, share)
	both = lerpf(from.both, to.both, share)
	elbows = from.elbows.lerp(to.elbows, share)
	works = from.works.lerp(to.works, share)
	turn = pointing(aim)


## Brings all of it down by so much, with the knees bent.
func crouch(down: float) -> void:
	at.y -= down
	off.y -= down
	body.w += down


## Tips the weapon and the arms up by some radians, about the shoulders, to aim higher.
func raise(angle: float) -> void:
	var chest := Vector3(0, 1.17 - body.w, 0)
	var tipped := Quaternion(Vector3.RIGHT, angle)
	at = chest + tipped * (at - chest)
	off = chest + tipped * (off - chest)
	turn = tipped * turn
	body.y -= rad_to_deg(angle) * 0.3
