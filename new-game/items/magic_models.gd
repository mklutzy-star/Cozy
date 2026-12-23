class_name MagicModels
extends RefCounted
## The shapes of what spells make and somebody can carry off afterwards. They are made here
## and not in a file, in flat faces, in the tones that the effects of the magic are drawn in.

const MAKES: Array[String] = ["glass_root", "snow_block"]
const GLASS: Array[Color] = [Color("e6fff6"), Color("c4f0e4"), Color("8fd6c8"), Color("5aa89f")]
const SAND := Color("cbb07e")
const SNOW: Array[Color] = [Color("ffffff"), Color("eef5fd"), Color("d5e6f6"), Color("b4cfe9")]


static func has(id: String) -> bool:
	return MAKES.has(id)


static func make(id: String) -> ArrayMesh:
	var kit := MeshKit.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(id)
	match id:
		"glass_root":
			_root(kit, dice)
		"snow_block":
			_block(kit, dice)
	return kit.commit(null, null)


## Glass that has run down along the way of a lightning: it forks like a root, is rough with
## sand on the outside, and is thinnest at its tips. It stands on them.
static func _root(kit: MeshKit, dice: RandomNumberGenerator) -> void:
	_grow_down(kit, dice, Vector3(0, Items.ROOT_IS_LONG, 0), Vector3.DOWN, Items.ROOT_IS_LONG, 0.03, 0)


static func _grow_down(kit: MeshKit, dice: RandomNumberGenerator, from: Vector3, way: Vector3, long: float, thick: float, forks: int) -> void:
	var pieces := maxi(roundi(long / 0.055), 3)
	var at := from
	var points: Array[Vector3] = [from]
	var wide: Array[float] = [thick * 1.25]
	for n in pieces:
		var share := float(n + 1) / pieces
		way = (way + Vector3(dice.randf_range(-0.5, 0.5), dice.randf_range(-0.25, 0.05), dice.randf_range(-0.5, 0.5)) * 0.5).normalized()
		at += way * long / pieces
		at.y = maxf(at.y, 0.0)
		points.append(at)
		# It has knots where a bubble was in it.
		wide.append(lerpf(thick, thick * 0.22, share) * dice.randf_range(0.7, 1.35))
		if forks < 2 and n > 0 and n < pieces - 1 and dice.randf() < 0.62:
			var aside := Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU)
			_grow_down(kit, dice, at, (way * 0.55 + aside).normalized(), long * (1.0 - share) * dice.randf_range(0.5, 0.85) + 0.06, thick * (1.0 - share * 0.6) * 0.62, forks + 1)
	# In short lengths, so that every one has a tone of its own.
	for n in points.size() - 1:
		var tone := GLASS[clampi(dice.randi_range(0, 2) + (1 if n % 3 == 2 else 0), 0, 3)]
		if forks == 0 and n < 3 or dice.randf() < 0.14:
			tone = SAND.lerp(tone, 0.35)
		kit.tube([points[n], points[n + 1]], [wide[n], wide[n + 1]], 5, tone)


## Snow that is packed hard: a brick with its edges knocked off, pale blue where it is hollow.
static func _block(kit: MeshKit, dice: RandomNumberGenerator) -> void:
	var half := Items.BLOCK * 0.5
	const N := 4
	# The six sides, each in squares: which way it faces, and its two edges.
	for side: Array in [[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD], [Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.FORWARD, Vector3.UP], [Vector3.BACK, Vector3.LEFT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]]:
		var out: Vector3 = side[0]
		for x in N:
			for y in N:
				var corners: Array[Vector3] = []
				for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					corners.append(_on_block(out + (side[1] as Vector3) * ((x + corner.x) * 2.0 / N - 1.0) + (side[2] as Vector3) * ((y + corner.y) * 2.0 / N - 1.0), half))
				var is_rim := x == 0 or y == 0 or x == N - 1 or y == N - 1
				var tone := clampi(dice.randi_range(0, 1) + (0 if out.y > 0.5 else 1) + (1 if is_rim and dice.randf() < 0.3 else 0), 0, 3)
				for three: Array in [[0, 1, 2], [0, 2, 3]]:
					_face(kit, corners[three[0] as int], corners[three[1] as int], corners[three[2] as int], out, SNOW[tone])


## A point of a cube, on the block that comes of it: its corners are round and it is lumpy.
## The same point always comes to the same place, so that the sides meet.
static func _on_block(at: Vector3, half: Vector3) -> Vector3:
	var round_it := at.normalized() * 1.32
	var lump := sin(at.x * 5.1 + at.y * 3.7) * cos(at.z * 4.3 - at.x * 2.9) * 0.035
	return (at.lerp(round_it, 0.2) * (1.0 + lump)) * half + Vector3.UP * half.y


## One flat triangle that is seen from the side that `out` points to.
static func _face(kit: MeshKit, one: Vector3, two: Vector3, three: Vector3, out: Vector3, color: Color) -> void:
	var first := kit.vertices.size()
	for corner: Vector3 in [one, two, three]:
		kit.vertices.append(corner)
		kit.colors.append(color)
	# Its front is where its corners go round clockwise.
	if (three - one).cross(two - one).dot(out) > 0.0:
		kit.indices.append_array([first, first + 1, first + 2])
	else:
		kit.indices.append_array([first, first + 2, first + 1])
