class_name LookMeshes
extends RefCounted
## The shapes that a spell is built from where it is not a ball: a piece of dry stone wall,
## a clump of ice crystals, a block for a hedge, and an arrow or a dart. All but those two
## fill one cell, from -0.5 to 0.5 every way, and are stretched to the room that their
## ball has in its wall.
##
## COLOR.r is a number of its own for each stone or facet, and COLOR.g is 1 for what shows
## in the joints between them. UV runs over each face, from its foot at 0 to its top at 1.

## A wall is laid from this many different pieces, so that it doesn't repeat.
const KINDS := 3
## Which ends of its wall a piece is at. Both, for one that stands by itself.
const LEFT := 1
const RIGHT := 2
## How far a stone can be out of true, how wide the joints are, how far the face of a
## stone stands out of the wall, and how far in from its edges that face begins.
const ROUGH := 0.03
const JOINT := 0.014
const PROUD := 0.075
const HEWN := 0.16
## A course begins this far left of its cell, so that no joint runs straight up, and is
## this high. Every piece has the same, so that each fits the next.
const BONDS: Array[float] = [-0.62, -0.36, -0.56]
const COURSES: Array[float] = [0.0, 0.31, 0.69, 1.0]
## How many stones stand on edge along the top of one piece.
const COPES := 4
## How many squares a side of a block is cut into, so that it can bulge.
const CUTS := 5


## Stones in courses, with broken joints that go on into the next piece. Along the top of
## a wall stones stand on edge, a tall one and a short one by turns, as on a dry stone
## wall. At its ends no two courses stop at the same place.
static func stones(kind: int, is_top: bool, ends := 0) -> Mesh:
	return SpellLook.shared("stones %d %s %d" % [kind, is_top, ends], func() -> Mesh:
		var dice := RandomNumberGenerator.new()
		dice.seed = 77 + kind * 13 + int(is_top) + ends * 101
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var top := 0.26 if is_top else 0.5
		# What shows in the joints stops short of the shortest course.
		var core := Vector2(-0.5, 0.5)
		for course in BONDS.size():
			var low := lerpf(-0.5, top, COURSES[course])
			var high := lerpf(-0.5, top, COURSES[course + 1])
			var left := BONDS[course]
			var right := left + 1.0
			if ends & LEFT:
				left = -0.5 + dice.randf_range(-0.26, 0.2)
				core.x = maxf(core.x, left + 0.07)
			if ends & RIGHT:
				right = 0.5 + dice.randf_range(-0.2, 0.26)
				core.y = minf(core.y, right - 0.07)
			var cut := lerpf(left, right, dice.randf_range(0.34, 0.66))
			for span: Array in [[left, cut], [cut, right]]:
				_stone(tool, dice, Vector3(span[0] + JOINT, low + JOINT, -0.5), Vector3(span[1] - JOINT, high - JOINT, 0.5))
		if is_top:
			var from := -0.5 + (dice.randf_range(-0.1, 0.14) if ends & LEFT else 0.0)
			var to := 0.5 - (dice.randf_range(-0.1, 0.14) if ends & RIGHT else 0.0)
			var shares: Array[float] = []
			var all := 0.0
			for n in COPES:
				shares.append(dice.randf_range(0.65, 1.35))
				all += shares[n]
			var is_tall := dice.randf() < 0.5
			var at := from
			for share in shares:
				var next := at + share / all * (to - from)
				var high := dice.randf_range(0.57, 0.68) if is_tall else dice.randf_range(0.41, 0.5)
				_stone(tool, dice, Vector3(at + JOINT * 0.5, top, -0.54), Vector3(next - JOINT * 0.5, high, 0.54), dice.randf_range(-0.05, 0.05))
				is_tall = not is_tall
				at = next
		_box(tool, _corners(Vector3(core.x, -0.5, -0.4), Vector3(core.y, top - 0.03, 0.4)), Color(0.5, 1.0, 0.0))
		return tool.commit())


## Crystals that stand in a slab of ice and lean out of it. At the top of a wall the slab
## is broken off at a slant, so that the points stand free, and at its ends it stops
## short and crystals lean out of it.
static func crystals(kind: int, is_top := false, ends := 0) -> Mesh:
	return SpellLook.shared("crystals %d %s %d" % [kind, is_top, ends], func() -> Mesh:
		var dice := RandomNumberGenerator.new()
		dice.seed = 310 + kind * 7 + int(is_top) * 29 + ends * 53
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_crystal(tool, dice, Vector3(dice.randf_range(-0.1, 0.1), -0.5, dice.randf_range(-0.06, 0.06)), Vector3(dice.randf_range(-0.08, 0.08), 1.0, dice.randf_range(-0.06, 0.06)), 0.25, dice.randf_range(1.15, 1.4))
		var turn := dice.randf() * TAU
		for n in 5:
			var way := Vector2.from_angle(turn + TAU * n / 5.0 + dice.randf_range(-0.3, 0.3))
			var lean := dice.randf_range(0.12, 0.34)
			_crystal(tool, dice, Vector3(way.x * 0.3, -0.5, way.y * 0.2), Vector3(way.x * lean, 1.0, way.y * lean * 1.2), dice.randf_range(0.14, 0.21), dice.randf_range(0.6, 1.12))
		for side: int in [LEFT, RIGHT]:
			if ends & side:
				var out := -1.0 if side == LEFT else 1.0
				for n in 3:
					_crystal(tool, dice, Vector3(out * dice.randf_range(0.05, 0.22), dice.randf_range(-0.5, 0.1), dice.randf_range(-0.1, 0.1)), Vector3(out * dice.randf_range(0.45, 1.0), dice.randf_range(0.25, 1.0), dice.randf_range(-0.25, 0.25)), dice.randf_range(0.11, 0.17), dice.randf_range(0.42, 0.72))
		var from := -0.5 + (dice.randf_range(0.08, 0.3) if ends & LEFT else 0.0)
		var to := 0.5 - (dice.randf_range(0.08, 0.3) if ends & RIGHT else 0.0)
		var parts := 3 if is_top else 1
		for n in parts:
			var slab := _corners(Vector3(lerpf(from, to, float(n) / parts), -0.5, -0.27), Vector3(lerpf(from, to, float(n + 1) / parts), 0.5, 0.27))
			if is_top:
				for pair: Array in [[3, 7], [2, 6]]:
					var high := dice.randf_range(-0.16, 0.36)
					slab[pair[0]].y = high + dice.randf_range(-0.08, 0.08)
					slab[pair[1]].y = high + dice.randf_range(-0.08, 0.08)
			_box(tool, slab, Color(0.5, 1.0, 0.0))
		return tool.commit())


## A block with its sides cut into squares. NORMAL is the way that each corner bulges, and
## UV2.x says which side it is on: 0 to 3 go round it from the front, 4 is the top and 5
## the bottom.
static func block() -> Mesh:
	return SpellLook.shared("block", func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sides: Array[Basis] = [Basis.IDENTITY, Basis(Vector3.UP, PI / 2.0), Basis(Vector3.UP, PI), Basis(Vector3.UP, -PI / 2.0), Basis(Vector3.RIGHT, -PI / 2.0), Basis(Vector3.RIGHT, PI / 2.0)]
		var from := 0
		for side in sides:
			for j in CUTS + 1:
				for i in CUTS + 1:
					var at := side * Vector3(float(i) / CUTS - 0.5, float(j) / CUTS - 0.5, 0.5)
					tool.set_normal(at.normalized())
					tool.set_uv(Vector2(float(i) / CUTS, float(j) / CUTS))
					tool.set_uv2(Vector2(sides.find(side), 0))
					tool.set_color(Color(0.5, 0.0, 0.0))
					tool.add_vertex(at)
			for j in CUTS:
				for i in CUTS:
					var corner := from + j * (CUTS + 1) + i
					for n: int in [0, CUTS + 2, 1, 0, CUTS + 1, CUTS + 2]:
						tool.add_index(corner + n)
			from += (CUTS + 1) * (CUTS + 1)
		return tool.commit())


## An arrow along y, from its tail at -1 to its point at 1: a shaft with a head that has
## barbs. UV runs over each facet, as it does on a stone.
static func arrow() -> Mesh:
	return _turned("arrow", [Vector2(-1.0, 0.0), Vector2(-0.95, 0.1), Vector2(0.2, 0.085), Vector2(0.06, 0.42), Vector2(1.0, 0.0)], false)


## A dart of something that runs, along y from -1 to 1: thick behind its point and drawn
## out to nothing. UV.x runs along it and UV.y round it.
static func dart() -> Mesh:
	return _turned("dart", [Vector2(-1.0, 0.0), Vector2(-0.35, 0.12), Vector2(0.38, 0.3), Vector2(0.76, 0.2), Vector2(1.0, 0.0)], true)


## Something with six sides, turned round y. Each ring is how far along it is and how wide
## it is there.
static func _turned(what: String, rings: Array[Vector2], runs: bool) -> Mesh:
	return SpellLook.shared(what, func() -> Mesh:
		const SIDES := 6
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var dice := RandomNumberGenerator.new()
		dice.seed = 5
		for ring in rings.size() - 1:
			for side in SIDES:
				var four: Array[Vector3] = []
				for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var at := rings[ring + corner.y]
					var turn := TAU * (side + corner.x) / SIDES
					four.append(Vector3(cos(turn) * at.y, at.x, -sin(turn) * at.y))
				var along := Vector2(rings[ring].x + 1.0, rings[ring + 1].x + 1.0) / 2.0
				var uvs: Array[Vector2] = [Vector2(along.x, float(side) / SIDES), Vector2(along.x, float(side + 1) / SIDES), Vector2(along.y, float(side + 1) / SIDES), Vector2(along.y, float(side) / SIDES)]
				if not runs:
					uvs = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
				_face(tool, four, Color(dice.randf(), 0.0, 0.0), uvs)
		return tool.commit())


# --- How they are put together -------------------------------------------------------------

## One stone: a box that is a little out of true. On both sides of the wall its face stands
## out, as far as it was left when it was hewn, and `lean` tips it over along the wall.
## UV runs over the whole of each of those two sides.
static func _stone(tool: SurfaceTool, dice: RandomNumberGenerator, low: Vector3, high: Vector3, lean := 0.0) -> void:
	var tint := Color(dice.randf(), 0.0, 0.0)
	var corners := _corners(low, high)
	for n in 8:
		corners[n] += Vector3(dice.randf_range(-ROUGH, ROUGH), dice.randf_range(-ROUGH, ROUGH), 0.0)
		if corners[n].y > (low.y + high.y) / 2.0:
			corners[n].x += lean
	for side: Array in [[7, 6, 2, 3], [0, 1, 5, 4], [5, 1, 2, 6], [0, 4, 7, 3]]:
		_face(tool, [corners[side[0]], corners[side[1]], corners[side[2]], corners[side[3]]] as Array[Vector3], tint)
	for side: Array in [[4, 5, 6, 7], [1, 0, 3, 2]]:
		var outer: Array[Vector3] = [corners[side[0]], corners[side[1]], corners[side[2]], corners[side[3]]]
		var middle := (outer[0] + outer[1] + outer[2] + outer[3]) / 4.0
		var out := Vector3(0, 0, signf(middle.z) * dice.randf_range(0.02, PROUD))
		var inner: Array[Vector3] = []
		for corner in outer:
			inner.append(corner.lerp(middle, HEWN * 2.0) + out)
		const UVS: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		const IN: Array[Vector2] = [Vector2(HEWN, HEWN), Vector2(1.0 - HEWN, HEWN), Vector2(1.0 - HEWN, 1.0 - HEWN), Vector2(HEWN, 1.0 - HEWN)]
		_face(tool, inner, tint, IN)
		for n in 4:
			var next := (n + 1) % 4
			_face(tool, [outer[n], outer[next], inner[next], inner[n]] as Array[Vector3], tint, [UVS[n], UVS[next], IN[next], IN[n]] as Array[Vector2])


## One crystal with six sides, from its foot along `axis`, with a point on it.
static func _crystal(tool: SurfaceTool, dice: RandomNumberGenerator, foot: Vector3, axis: Vector3, wide: float, long: float) -> void:
	const SIDES := 6
	axis = axis.normalized()
	var across := axis.cross(Vector3.BACK).normalized()
	var shoulder := foot + axis * long * 0.74
	var turn := dice.randf() * TAU
	for side in SIDES:
		var a := across.rotated(axis, turn + TAU * side / SIDES)
		var b := across.rotated(axis, turn + TAU * (side + 1) / SIDES)
		var tint := Color(dice.randf(), 0.0, 0.0)
		_face(tool, [foot + a * wide, foot + b * wide, shoulder + b * wide * 0.86, shoulder + a * wide * 0.86] as Array[Vector3], tint)
		_face(tool, [shoulder + a * wide * 0.86, shoulder + b * wide * 0.86, foot + axis * long, foot + axis * long] as Array[Vector3], Color(tint.r * 0.5 + 0.5, 0.0, 0.0))


## The eight corners of a box.
static func _corners(low: Vector3, high: Vector3) -> Array[Vector3]:
	return [low, Vector3(high.x, low.y, low.z), Vector3(high.x, high.y, low.z), Vector3(low.x, high.y, low.z), Vector3(low.x, low.y, high.z), Vector3(high.x, low.y, high.z), high, Vector3(low.x, high.y, high.z)]


static func _box(tool: SurfaceTool, corners: Array[Vector3], tint: Color) -> void:
	for side: Array in [[4, 5, 6, 7], [1, 0, 3, 2], [5, 1, 2, 6], [0, 4, 7, 3], [7, 6, 2, 3], [0, 1, 5, 4]]:
		_face(tool, [corners[side[0]], corners[side[1]], corners[side[2]], corners[side[3]]] as Array[Vector3], tint)


## One flat face. Its corners go round it against the clock, seen from outside, from its
## lower left. Two corners in one place make a point of it.
static func _face(tool: SurfaceTool, four: Array[Vector3], tint: Color, uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]) -> void:
	var normal := ((four[1] - four[0]).cross(four[2] - four[0]) + (four[2] - four[0]).cross(four[3] - four[0])).normalized()
	for three: Array in [[0, 2, 1], [0, 3, 2]]:
		if four[three[0]].is_equal_approx(four[three[1]]) or four[three[1]].is_equal_approx(four[three[2]]) or four[three[0]].is_equal_approx(four[three[2]]):
			continue
		for corner: int in three:
			tool.set_normal(normal)
			tool.set_uv(uvs[corner])
			tool.set_color(tint)
			tool.add_vertex(four[corner])
