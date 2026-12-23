class_name LookReaction
extends RefCounted
## What is seen where two spells meet and make something that neither was alone: steam
## where fire meets water, frost where water meets wind, a spatter of melted rock, a cloud
## of dust, a burst of leaves. Which one it is follows from what the two can do together
## (`Ball.makes_with`). No pair of elements is named in here, so a new line in `Ball.DOES`
## needs a line in `SHOWN_AS` only if it should not look like a ripple in the air.

## What each thing that two can make is shown as. Several look alike.
const SHOWN_AS := {
	"steam": "steam", "warm": "steam", "boiler": "steam", "spring": "steam",
	"rain": "rain",
	"chill": "frost",
	"molten": "lava",
	"mud": "mud",
	"dust": "dust",
	"black_fire": "black fire",
	"flare": "flare",
	"rise_from_ash": "ash",
	"lush": "leaves", "root": "leaves", "sow": "leaves", "glasshouse": "leaves", "held_open": "leaves",
	"open_flowers": "petals", "night_flowers": "petals", "season": "petals",
	"lens": "prism", "rainbow": "prism",
	"glow_stone": "glow",
	"ink": "ink",
	"memory": "eclipse", "still": "eclipse",
}
## More than this many in one tick, or at one time, would be more than anybody could see or
## a tablet draw: a whole wall can change within a second.
const MOST := 2
const MOST_AT_ONCE := 9

const STEAM := Color(0.95, 0.97, 1.0)
const DROP := Color(0.62, 0.84, 0.96)
const ICE := Color(0.80, 0.93, 1.0)
const GLOWING := Color(1.0, 0.62, 0.20)
const CRUST := Color(0.25, 0.20, 0.20)
const MUD := Color(0.42, 0.31, 0.21)
const SAND := Color(0.86, 0.76, 0.54)
const NIGHT := Color(0.20, 0.11, 0.40)
const GOLD := Color(1.0, 0.90, 0.58)
const LEAF := Color(0.42, 0.66, 0.28)
const PETALS: Array[Color] = [Color(0.93, 0.42, 0.52), Color(0.98, 0.95, 0.90), Color(0.56, 0.52, 0.90)]
const RAINBOW: Array[Color] = [Color(0.95, 0.35, 0.30), Color(0.98, 0.85, 0.35), Color(0.45, 0.80, 0.40), Color(0.40, 0.60, 0.95)]
const RIPPLE := Color(0.62, 0.96, 0.94)

static var _tick := -1
static var _in_tick := 0
static var _at_once := 0


## What is seen where something came to what `was` there: what the two make together
## (`Ball.makes_with`), or only what came as it breaks, if that is nothing new. It is null
## when enough is going off already. It frees itself.
static func burst(was: Ball, came: Ball, made: Array[String], radius: float, at: Vector3) -> Node3D:
	if _tick != Engine.get_physics_frames():
		_tick = Engine.get_physics_frames()
		_in_tick = 0
	if _in_tick >= MOST or _at_once >= MOST_AT_ONCE:
		return null
	_in_tick += 1
	var all := Node3D.new()
	all.position = at
	all.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	all.tree_entered.connect(func() -> void: _at_once += 1)
	all.tree_exited.connect(func() -> void: _at_once -= 1)
	all.ready.connect(func() -> void: all.create_tween().tween_callback(all.queue_free).set_delay(1.8))
	all.add_child(Shapes.flash(Vector3.ZERO, PageMarks.mixed(came), 1.6, 4.0, 0.3))
	if made.is_empty():
		# Nothing new comes of it, so what came only breaks on what was there.
		all.add_child(SpellLook.burst(came, radius * 0.8, Vector3.ZERO, Vector3.UP))
		return all
	var size := clampf(radius, 0.18, 1.2)
	var up := Vector3.UP * size
	var star := SpellLook.splash(was.join(came), false)
	star.scale = Vector3.ONE * clampf(size * 6.5, 0.8, 9.0)
	all.add_child(star)
	match SHOWN_AS.get(made[0], "ripple") as String:
		"steam":
			# It hisses up in white puffs, and spits.
			all.add_child(Shapes.smoke(Vector3.ZERO, STEAM, 14, size * 2.8, 2.4, 1.4, 0.9))
			all.add_child(Shapes.sparks(Vector3.ZERO, DROP, 12, 3.2, 0.5, size * 0.16, 7.0))
		"rain":
			all.add_child(Shapes.smoke(up * 1.5, Color(0.70, 0.75, 0.84), 10, size * 2.6, 0.7, 1.5, 1.3))
			all.add_child(Shapes.sparks(up * 1.5, DROP, 24, 1.2, 0.9, size * 0.14, 12.0))
		"frost":
			# Splinters of ice fly out and a white breath rolls along the ground.
			all.add_child(Shapes.sparks(Vector3.ZERO, ICE, 20, 4.2, 0.6, size * 0.24, 9.0))
			all.add_child(Shapes.dust_ring(-up, Color(0.93, 0.97, 1.0), size * 4.0, 14))
		"lava":
			# Drops of melted rock arc out and bits of crust with them.
			all.add_child(Shapes.sparks(Vector3.ZERO, GLOWING, 22, 3.8, 0.9, size * 0.26, 11.0))
			all.add_child(Shapes.clods(Vector3.ZERO, CRUST, 8, size * 0.5, 3.2))
			all.add_child(Shapes.smoke(up, Color(0.30, 0.27, 0.27), 6, size * 2.0, 1.2, 1.2))
		"mud":
			all.add_child(Shapes.clods(Vector3.ZERO, MUD, 14, size * 0.55, 3.0))
			all.add_child(Shapes.sparks(Vector3.ZERO, MUD.lightened(0.25), 12, 2.6, 0.6, size * 0.2, 11.0))
		"dust":
			all.add_child(Shapes.dust_ring(-up, SAND, size * 5.0, 18))
			all.add_child(Shapes.smoke(Vector3.ZERO, SAND, 10, size * 2.6, 1.0, 1.5, 1.4))
		"black fire":
			all.add_child(Shapes.sparks(Vector3.ZERO, Color(0.62, 0.36, 0.95), 18, 2.6, 0.8, size * 0.2, -2.5))
			all.add_child(Shapes.smoke(Vector3.ZERO, NIGHT, 8, size * 2.2, 1.6, 1.0))
		"flare":
			# Too bright to look at, for a moment.
			all.add_child(Shapes.flash(Vector3.ZERO, GOLD, 3.2, 7.0, 0.45))
			all.add_child(Shapes.sparks(Vector3.ZERO, Color(1.0, 0.98, 0.86), 26, 5.0, 0.5, size * 0.2, 0.0))
		"ash":
			# It burns up, and green comes back out of the ash.
			all.add_child(Shapes.sparks(Vector3.ZERO, GLOWING, 16, 2.4, 0.9, size * 0.16, -1.5))
			all.add_child(Shapes.smoke(Vector3.ZERO, Color(0.36, 0.34, 0.33), 7, size * 2.2, 1.4, 1.2))
			all.add_child(Shapes.burst(Vector3.ZERO, LEAF, 8, size * 0.6, 1.4, 1.3, 1.4, 1.5))
		"leaves":
			all.add_child(Shapes.burst(Vector3.ZERO, LEAF, 18, size * 0.8, 2.0, 1.3, 1.6, 2.0))
			all.add_child(Shapes.burst(Vector3.ZERO, LEAF.lightened(0.3), 8, size * 0.6, 1.4, 1.1, 1.4, 1.5))
		"petals":
			for n in PETALS.size():
				all.add_child(Shapes.burst(Vector3.ZERO, PETALS[n], 8, size * 0.55, 1.6 + 0.3 * n, 1.5, 1.6, 1.2))
		"prism":
			# Every colour that is in white.
			for n in RAINBOW.size():
				all.add_child(Shapes.sparks(Vector3.ZERO, RAINBOW[n], 7, 2.6 + 0.4 * n, 0.8, size * 0.18, 0.0))
		"glow":
			all.add_child(Shapes.clods(Vector3.ZERO, GOLD, 9, size * 0.4, 2.8))
			all.add_child(Shapes.sparks(Vector3.ZERO, GOLD, 12, 2.2, 0.9, size * 0.14, -0.6))
		"ink":
			all.add_child(Shapes.sparks(Vector3.ZERO, Color(0.06, 0.04, 0.12), 22, 3.4, 0.7, size * 0.24, 11.0))
			all.add_child(Shapes.smoke(Vector3.ZERO, NIGHT.darkened(0.5), 6, size * 1.8, 0.6, 1.0))
		"eclipse":
			# Light and dark fly apart.
			all.add_child(Shapes.sparks(Vector3.ZERO, Color(1.0, 0.97, 0.84), 12, 3.0, 0.8, size * 0.18, 0.0))
			all.add_child(Shapes.sparks(Vector3.ZERO, NIGHT, 12, 2.2, 1.0, size * 0.22, 0.0))
			all.add_child(Shapes.smoke(Vector3.ZERO, NIGHT, 5, size * 2.0, 0.5, 1.1))
		_:
			# The air itself gives, and springs back.
			all.add_child(Shapes.sparks(Vector3.ZERO, RIPPLE, 16, 4.4, 0.45, size * 0.18, 0.0))
			var ring := SpellLook.splash(was.join(came), true)
			ring.basis = Basis(Vector3.RIGHT, -PI / 2.0).scaled_local(Vector3.ONE * clampf(size * 9.0, 1.0, 14.0))
			all.add_child(ring)
	return all
