@tool
class_name IslandBuilder
extends RefCounted
## Shapes the island and saves it as island.scn, so the game only has to load it.
## To reshape it: change the numbers here, then run tools/rebuild_island.gd.
## North is -Z, east is +X, sea level is y = 0, and one unit is one metre.

const SEED := 1887
const SIZE := 512.0
const CELL := 2.0
const VERTS := 257
## The town's land adds a second square to the east.
const FULL_COLUMNS := 513
const FULL_SIZE := Vector2(1024, 512)
## Ground from here eastwards comes from the town plan.
const TOWN_EDGE := 88.0
const CHUNK_CELLS := 32
const MASK_COLUMNS := 2048
const MASK_ROWS := 1024
const MASK_SCALE := 2.0
const TARN_CENTRE := Vector2(5, 35)
const TARN_LEVEL := 5.4

## Footpaths, as points on the map (x, z).
const PATHS: Array = [
	[Vector2(168, 12), Vector2(128, 2), Vector2(86, 6), Vector2(50, 16), Vector2(36, 2),
		Vector2(8, -4), Vector2(-28, 4), Vector2(-52, -10), Vector2(-44, -34), Vector2(-20, -46)],
	[Vector2(50, 16), Vector2(44, 48), Vector2(30, 76), Vector2(12, 104)],
	[Vector2(86, 6), Vector2(96, 44), Vector2(108, 78), Vector2(114, 106)],
	[Vector2(-28, 4), Vector2(-66, 22), Vector2(-108, 28), Vector2(-138, 22)],
]

const CAUSEWAY_PATH: Array = [Vector2(528, 16), Vector2(566, 19), Vector2(606, 25)]

var heights := PackedFloat32Array()
var columns := VERTS
var town := TownPlan.new()
var path_distance := PackedFloat32Array()
var rng := RandomNumberGenerator.new()
var warp := _noise(0.009, 3, 1)
var broad := _noise(0.008, 4, 2)
var fine := _noise(0.045, 4, 3)
var patchy := _noise(0.02, 3, 4)


static func build() -> Error:
	return IslandBuilder.new()._build()


func _build() -> Error:
	rng.seed = SEED
	_shape_land()
	_erode(20000)
	_remove_spikes()
	_place_features()
	_trace_paths()
	_join_town_land()

	var root := Node3D.new()
	root.name = "Island"
	root.set_script(load("res://island/island.gd"))
	var mask := _paint_mask()
	_add_ground(root, mask)
	_add_collision(root)
	_add_water(root)
	_add_plants_and_rocks(root, mask)

	var scene := PackedScene.new()
	var error := scene.pack(root)
	root.free()
	if error == OK:
		# Not compressed here: the download's zip packs it smaller by itself.
		error = ResourceSaver.save(scene, "res://island/island.scn")
	return error


# --- Shape -------------------------------------------------------------------

func _shape_land() -> void:
	heights.resize(VERTS * VERTS)
	for j in VERTS:
		for i in VERTS:
			heights[j * VERTS + i] = _raw_height(_to_world(i), _to_world(j))


## Distance in metres from the shoreline: positive on land, negative at sea.
func _inland(p: Vector2) -> float:
	var q := p + Vector2(warp.get_noise_2d(p.x, p.y), warp.get_noise_2d(p.x + 700.0, p.y)) * 34.0
	var land := (1.0 - (q / Vector2(190, 150)).length()) * 150.0
	land = _smooth_max(land, 46.0 - q.distance_to(Vector2(118, 122)), 18.0) # south-east headland
	land = _smooth_min(land, q.distance_to(Vector2(8, 190)) - 78.0, 18.0) # south bay
	land = _smooth_min(land, q.distance_to(Vector2(-208, 24)) - 44.0, 12.0) # west cove
	return land + fine.get_noise_2d(p.x, p.y) * 7.0


## 0 on soft, sandy coast and 1 on rocky coast.
func _cliffness(p: Vector2) -> float:
	var north_west := smoothstep(-0.1, 0.4, p.normalized().dot(Vector2(-0.5, -0.866)))
	var headland := 1.0 - smoothstep(34.0, 62.0, p.distance_to(Vector2(136, 136)))
	var cove := smoothstep(34.0, 64.0, p.distance_to(Vector2(-160, 24)))
	var town_cliffs := smoothstep(150.0, 210.0, p.x) * (1.0 - smoothstep(-100.0, -60.0, p.y))
	return maxf(maxf(north_west * cove, headland), town_cliffs)


func _raw_height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var s := _inland(p)
	var small := fine.get_noise_2d(x, z)
	var plain := 7.0 + broad.get_noise_2d(x, z) * 7.0 + small * 1.1
	plain += 9.0 * exp(-p.distance_squared_to(Vector2(116, 112)) / (2.0 * 32.0 * 32.0))
	plain += _crag(p)

	var soft: float
	if s < 0.0:
		soft = s * 0.09 - maxf(0.0, -s - 14.0) * 0.12
	else:
		var beach := minf(s, 30.0) * 0.05
		var dune_height := 3.4 + patchy.get_noise_2d(x * 2.0, z * 2.0) * 5.0
		var dunes := maxf(0.0, dune_height) * exp(-pow((s - 40.0) / 13.0, 2.0))
		soft = lerpf(beach + dunes, plain, smoothstep(26.0, 84.0, s))

	var hard: float
	if s < 0.0:
		hard = -0.4 + s * 0.22 + absf(small) * 2.0
	else:
		var face := smoothstep(2.0, 12.0 + small * 6.0, s)
		hard = lerpf(0.2 + absf(small) * 2.0, plain + 6.0, face)
		hard = lerpf(hard, plain, smoothstep(12.0, 80.0, s))
	return maxf(lerpf(soft, hard, _cliffness(p)), -16.0)


## A tilted slab of hard rock, like the Whin Sill: a gentle climb from the south
## and a sheer drop to the north.
func _crag(p: Vector2) -> float:
	var start := Vector2(-125, 10)
	var along := Vector2(0.867, -0.499)
	var north := Vector2(-0.499, -0.867)
	var t := (p - start).dot(along) / 196.0
	var q := (p - start).dot(north) + fine.get_noise_2d(p.x * 0.9, p.y * 0.9) * 10.0
	var ridge := smoothstep(-0.12, 0.5, t) * (1.0 - smoothstep(0.66, 1.12, t))
	ridge *= 1.0 + broad.get_noise_2d(p.x * 1.6, 40.0) * 0.25
	var side: float
	if q < 0.0:
		side = pow(1.0 - smoothstep(0.0, 125.0, -q), 1.25)
	else:
		side = lerpf(1.0, 0.24, smoothstep(0.0, 11.0, q)) * (1.0 - smoothstep(9.0, 46.0, q))
	return 36.0 * ridge * side


## Rain running downhill cuts gullies and drops silt on the flats.
func _erode(drops: int) -> void:
	var brush: Array[Vector2i] = []
	var weights := PackedFloat32Array()
	var total := 0.0
	for y in range(-2, 3):
		for x in range(-2, 3):
			var weight := 2.5 - Vector2(x, y).length()
			if weight > 0.0:
				brush.append(Vector2i(x, y))
				weights.append(weight)
				total += weight
	for drop in drops:
		var pos := Vector2(rng.randf_range(4, VERTS - 5), rng.randf_range(4, VERTS - 5))
		var direction := Vector2.ZERO
		var speed := 1.0
		var water := 1.0
		var silt := 0.0
		for step in 32:
			var i := int(pos.x)
			var j := int(pos.y)
			var u := pos.x - i
			var v := pos.y - j
			var k := j * VERTS + i
			var a := heights[k]
			var b := heights[k + 1]
			var c := heights[k + VERTS]
			var d := heights[k + VERTS + 1]
			var here := lerpf(lerpf(a, b, u), lerpf(c, d, u), v)
			if here < 0.5:
				break
			var gradient := Vector2(lerpf(b - a, d - c, v), lerpf(c - a, d - b, u))
			direction = (direction * 0.1 - gradient * 0.9).normalized()
			if direction == Vector2.ZERO:
				break
			pos += direction
			if pos.x < 4 or pos.y < 4 or pos.x > VERTS - 5 or pos.y > VERTS - 5:
				break
			var fall := _grid_height(pos.x, pos.y) - here
			var capacity := maxf(-fall, 0.01) * speed * water * 3.0
			if silt > capacity or fall > 0.0:
				var amount := minf(fall, silt) if fall > 0.0 else (silt - capacity) * 0.3
				silt -= amount
				heights[k] += amount * (1.0 - u) * (1.0 - v)
				heights[k + 1] += amount * u * (1.0 - v)
				heights[k + VERTS] += amount * (1.0 - u) * v
				heights[k + VERTS + 1] += amount * u * v
			else:
				var amount := minf((capacity - silt) * 0.25, -fall)
				silt += amount
				for n in brush.size():
					heights[k + brush[n].y * VERTS + brush[n].x] -= amount * weights[n] / total
			speed = sqrt(maxf(0.0, speed * speed - fall * 2.0))
			water *= 0.98


## No point may stand above or below all of its neighbours.
func _remove_spikes() -> void:
	for pass_number in 3:
		var old := heights.duplicate()
		for j in range(1, VERTS - 1):
			for i in range(1, VERTS - 1):
				var k := j * VERTS + i
				var sides: Array[float] = [old[k - 1], old[k + 1], old[k - VERTS], old[k + VERTS]]
				sides.sort()
				heights[k] = lerpf(clampf(old[k], sides[1], sides[2]), old[k], 0.25)


## Draws each footpath on the map and cuts it into the hillside, so that it
## climbs steadily enough to walk.
func _trace_paths() -> void:
	path_distance.resize(MASK_COLUMNS * MASK_ROWS)
	path_distance.fill(99.0)
	for points: Array in PATHS:
		var line := path_line(points)
		var levels := PackedFloat32Array()
		for point in line:
			levels.append(height(point.x, point.y))
		var smooth := PackedFloat32Array()
		for n in line.size():
			var sum := 0.0
			var weight := 0.0
			for other in range(maxi(n - 75, 0), mini(n + 76, line.size())):
				var share := 76.0 - absf(other - n)
				sum += levels[other] * share
				weight += share
			smooth.append(sum / weight)
		_stamp_path(line)
		_cut_path(line, smooth)


## The points of a footpath, about half a metre apart, with a natural wander.
func path_line(points: Array) -> PackedVector2Array:
	var curve := Curve2D.new()
	curve.bake_interval = 0.5
	for n in points.size():
		var before: Vector2 = points[maxi(n - 1, 0)]
		var after: Vector2 = points[mini(n + 1, points.size() - 1)]
		var handle := (after - before) / 6.0
		curve.add_point(points[n], -handle, handle)
	var line := curve.get_baked_points()
	for n in line.size():
		var at := line[n]
		line[n] += Vector2(patchy.get_noise_2d(at.x, at.y), patchy.get_noise_2d(at.y, at.x)) * 5.0
	return line


func _stamp_path(line: PackedVector2Array) -> void:
	for point in line:
		if town.inside_wall(point):
			continue
		var centre := (point + Vector2.ONE * SIZE / 2.0) * MASK_SCALE
		for y in range(maxi(int(centre.y) - 8, 0), mini(int(centre.y) + 9, MASK_ROWS)):
			for x in range(maxi(int(centre.x) - 8, 0), mini(int(centre.x) + 9, MASK_COLUMNS)):
				var k := y * MASK_COLUMNS + x
				path_distance[k] = minf(path_distance[k], centre.distance_to(Vector2(x, y)) / MASK_SCALE)


func _cut_path(line: PackedVector2Array, levels: PackedFloat32Array) -> void:
	var nearest: Dictionary[int, float] = {}
	var level: Dictionary[int, float] = {}
	for n in line.size():
		var cell := (line[n] + Vector2.ONE * SIZE / 2.0) / CELL
		for y in range(maxi(int(cell.y) - 5, 0), mini(int(cell.y) + 7, VERTS)):
			for x in range(maxi(int(cell.x) - 5, 0), mini(int(cell.x) + 7, VERTS)):
				var k := y * VERTS + x
				var distance := cell.distance_to(Vector2(x, y)) * CELL
				if distance < nearest.get(k, 99.0):
					nearest[k] = distance
					level[k] = levels[n]
	for k in nearest:
		heights[k] = lerpf(level[k], heights[k], smoothstep(2.8, 10.0, nearest[k]))


## Places that must keep an exact shape, so they are set after the rain.
func _place_features() -> void:
	for j in VERTS:
		for i in VERTS:
			var p := Vector2(_to_world(i), _to_world(j))
			var h := heights[j * VERTS + i]
			# Level meadow, left clear for whatever gets built later.
			var meadow := 1.0 - smoothstep(22.0, 52.0, p.distance_to(Vector2(88, 2)))
			h = lerpf(h, 7.2 + fine.get_noise_2d(p.x, p.y) * 0.5, meadow * 0.9)
			# Tarn: a pool in the low ground.
			var shore := p.distance_to(TARN_CENTRE) + patchy.get_noise_2d(p.x, p.y) * 14.0
			h = lerpf(h, TARN_LEVEL + 0.9, 1.0 - smoothstep(26.0, 48.0, shore))
			h -= 3.0 * (1.0 - smoothstep(6.0, 25.0, shore))
			# Causeway: a sand bar heading for the mainland, still under the tide.
			var from := Vector2(158, 12)
			var to := Vector2(256, 32)
			var t := clampf((p - from).dot(to - from) / from.distance_squared_to(to), 0.0, 1.0)
			var off := p.distance_to(from.lerp(to, t)) + fine.get_noise_2d(p.x, p.y) * 5.0
			var crest := lerpf(1.1, -0.3, smoothstep(0.0, 0.4, t)) - 1.6 * smoothstep(0.74, 0.86, t)
			h = _smooth_max(h, crest - pow(off / 13.0, 2.0) * 1.3, 0.5)
			heights[j * VERTS + i] = h


## Adds the town's ground, which its plan has already shaped, to the east.
func _join_town_land() -> void:
	var joined := TownPlan.heights()
	for j in VERTS:
		for i in VERTS:
			if _to_world(i) < TOWN_EDGE:
				joined[j * FULL_COLUMNS + i] = heights[j * VERTS + i]
	heights = joined
	columns = FULL_COLUMNS
	_stamp_path(path_line(CAUSEWAY_PATH))


# --- Ground ------------------------------------------------------------------

## R = footpath, G = rock, B = sand, A = heather. Anything left over is grass.
func _paint_mask() -> Image:
	var data := PackedByteArray()
	data.resize(MASK_COLUMNS * MASK_ROWS * 4)
	for y in MASK_ROWS:
		for x in MASK_COLUMNS:
			var wx := (x + 0.5) / MASK_SCALE - SIZE / 2.0
			var wz := (y + 0.5) / MASK_SCALE - SIZE / 2.0
			var h := height(wx, wz)
			var speckle := fine.get_noise_2d(wx * 3.0, wz * 3.0)
			var k := y * MASK_COLUMNS + x
			var path := 1.0 - smoothstep(0.6, 1.5, path_distance[k] + speckle * 0.8)
			var rock := 0.0
			var sand := 0.0
			var heather := 0.0
			if h < -3.0:
				sand = 1.0
			else:
				var slope := 1.0 - normal(wx, wz).y
				var p := Vector2(wx, wz)
				rock = smoothstep(0.17, 0.27, slope + speckle * 0.07)
				var rocky_shore := _cliffness(p) * (1.0 - smoothstep(1.5, 4.0, h))
				rock = maxf(rock, rocky_shore)
				sand = (1.0 - smoothstep(1.5, 3.2, h + speckle * 1.6)) * (1.0 - rock)
				var high := smoothstep(11.0, 19.0, h + patchy.get_noise_2d(wx, wz) * 9.0)
				heather = high * (1.0 - rock) * smoothstep(-0.25, 0.15, patchy.get_noise_2d(wx + 300.0, wz))
				if wx > TOWN_EDGE and town.inside_wall(p):
					heather = 0.0
					sand = 0.0
				var pool := p.distance_to(TARN_CENTRE)
				if pool < 40.0 and h < TARN_LEVEL + 0.12:
					sand = 0.0
					path = 1.0
			data[k * 4] = int(clampf(path, 0.0, 1.0) * 255.0)
			data[k * 4 + 1] = int(clampf(rock, 0.0, 1.0) * 255.0)
			data[k * 4 + 2] = int(clampf(sand, 0.0, 1.0) * 255.0)
			data[k * 4 + 3] = int(clampf(heather, 0.0, 1.0) * 255.0)
	return Image.create_from_data(MASK_COLUMNS, MASK_ROWS, false, Image.FORMAT_RGBA8, data)


## One tiling texture with four patterns: R grass, G rock, B sand ripples, A mottling.
func _detail_texture() -> Texture2D:
	const N := 512
	var grass := _noise(0.07, 5, 11).get_seamless_image(N, N)
	var cracks_noise := _noise(0.022, 3, 12)
	cracks_noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	cracks_noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var cracks := cracks_noise.get_seamless_image(N, N)
	var mottle := _noise(0.012, 4, 13).get_seamless_image(N, N)
	var image := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var m := mottle.get_pixel(x, y).r
			var ripple := 0.5 + 0.5 * sin(TAU * (12.0 * y / N) + m * 9.0)
			var rock := clampf(cracks.get_pixel(x, y).r * 0.7 + grass.get_pixel(x, y).r * 0.3, 0.0, 1.0)
			image.set_pixel(x, y, Color(grass.get_pixel(x, y).r, rock, ripple, m))
	return _saved_picture(image, "res://island/ground_detail.png")


## Keeps a picture in its own PNG, which packs far smaller than one inside the
## scene. Its import settings leave every pixel as it is and add the mipmaps.
func _saved_picture(image: Image, path: String) -> Texture2D:
	image.save_png(path)
	return load(path)


func _add_ground(root: Node3D, mask: Image) -> void:
	var material := ShaderMaterial.new()
	material.shader = load("res://island/ground.gdshader")
	material.set_shader_parameter("mask", _saved_picture(mask, "res://island/ground_mask.png"))
	material.set_shader_parameter("detail", _detail_texture())
	var paving := Image.create_from_data(MASK_COLUMNS, MASK_ROWS, false, Image.FORMAT_R8, town.paving)
	paving.generate_mipmaps()
	material.set_shader_parameter("paving", ImageTexture.create_from_image(paving))
	var ground := _group(root, "Ground")
	for cj in (VERTS - 1) / CHUNK_CELLS:
		for ci in (columns - 1) / CHUNK_CELLS:
			var highest := -INF
			var vertices := PackedVector3Array()
			var normals := PackedVector3Array()
			var indices := PackedInt32Array()
			var row := CHUNK_CELLS + 1
			for j in row:
				for i in row:
					var x := _to_world(ci * CHUNK_CELLS + i)
					var z := _to_world(cj * CHUNK_CELLS + j)
					highest = maxf(highest, height(x, z))
					vertices.append(Vector3(x, snappedf(height(x, z), 1.0 / 256.0), z)) # 2 mm, to pack smaller
					normals.append(normal(x, z))
			if highest < -6.0: # the sea hides it completely
				continue
			for j in CHUNK_CELLS:
				for i in CHUNK_CELLS:
					var k := j * row + i
					indices.append_array([k, k + 1, k + row, k + 1, k + row + 1, k + row])
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_INDEX] = indices
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, material)
			var chunk := MeshInstance3D.new()
			chunk.name = "Chunk_%d_%d" % [ci, cj]
			chunk.mesh = mesh
			_add(ground, chunk, root)


func _add_collision(root: Node3D) -> void:
	# A heightmap shape has one metre between points, so it is shrunk here and
	# scaled back up evenly on the node.
	# The physics engine wants squares, so the west and east halves are separate.
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	_add(root, body, root)
	for half in 2:
		var data := PackedFloat32Array()
		data.resize(VERTS * VERTS)
		for j in VERTS:
			for i in VERTS:
				data[j * VERTS + i] = heights[j * columns + i + half * (VERTS - 1)] / CELL
		var shape := HeightMapShape3D.new()
		shape.map_width = VERTS
		shape.map_depth = VERTS
		shape.map_data = data
		var collision := CollisionShape3D.new()
		collision.name = "West" if half == 0 else "East"
		collision.shape = shape
		collision.scale = Vector3.ONE * CELL
		collision.position.x = SIZE * half
		_add(body, collision, root)


func _add_water(root: Node3D) -> void:
	var depth := Image.create_from_data(columns, VERTS, false, Image.FORMAT_RF, heights.to_byte_array())
	depth.convert(Image.FORMAT_RH)
	var depth_texture := ImageTexture.create_from_image(depth)
	var ripples := _noise(0.02, 3, 21).get_seamless_image(256, 256)
	ripples.bump_map_to_normal_map(6.0)
	var ripple_texture := _saved_picture(ripples, "res://island/ripples.png")
	var water := _group(root, "Water")
	for tarn: bool in [false, true]:
		var material := ShaderMaterial.new()
		material.shader = load("res://island/water.gdshader")
		material.set_shader_parameter("ground_height", depth_texture)
		material.set_shader_parameter("ripples", ripple_texture)
		if tarn: # brown with peat
			material.set_shader_parameter("shallow", Color(0.21, 0.20, 0.15))
			material.set_shader_parameter("deep", Color(0.08, 0.09, 0.09))
		material.set_shader_parameter("still", 1.0 if tarn else 0.0)
		var plane := PlaneMesh.new()
		plane.size = Vector2(76, 76) if tarn else Vector2(3000, 3000)
		plane.material = material
		var surface := MeshInstance3D.new()
		surface.name = "Tarn" if tarn else "Sea"
		surface.mesh = plane
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		surface.position.x = SIZE / 2.0
		if tarn:
			surface.position = Vector3(TARN_CENTRE.x, TARN_LEVEL, TARN_CENTRE.y)
		_add(water, surface, root)


# --- Plants and rocks --------------------------------------------------------

func _add_plants_and_rocks(root: Node3D, mask: Image) -> void:
	var tree_spots: Array[Transform3D] = []
	var gorse_spots: Array[Transform3D] = []
	var rock_spots: Array[Transform3D] = []
	var half := SIZE / 2.0 - 8.0
	for tree: Array in town.data.trees:
		var p := Vector2(tree[0], tree[1])
		var lean := Basis(Vector3.UP, rng.randf_range(-0.5, 0.5))
		tree_spots.append(Transform3D(lean.scaled(Vector3.ONE * rng.randf_range(0.7, 1.1)), Vector3(p.x, height(p.x, p.y) - 0.15, p.y)))
	for attempt in 15000:
		var p := Vector2(rng.randf_range(-half, half + SIZE), rng.randf_range(-half, half))
		var h := height(p.x, p.y)
		if h < -1.5 or town.inside_wall(p) or _near_building(p) or _near_wall(p):
			continue
		var m := _mask_at(mask, p)
		var steep := 1.0 - normal(p.x, p.y).y
		var clear := m.r < 0.05 and _path_clear(p, 2.6)
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		if clear and h > 4.0 and h < 24.0 and steep < 0.12 and m.b < 0.1 and p.distance_to(Vector2(88, 2)) > 40.0 \
				and p.distance_to(TARN_CENTRE) > 30.0 and tree_spots.size() < 310 \
				and patchy.get_noise_2d(p.x + 900.0, p.y) > 0.12 and _apart(tree_spots, p, 5.0):
			# Trees keep their lean, because the wind always comes off the sea to the west.
			var size := rng.randf_range(0.8, 1.35)
			var lean := Basis(Vector3.UP, rng.randf_range(-0.5, 0.5))
			tree_spots.append(Transform3D(lean.scaled(Vector3.ONE * size), Vector3(p.x, h - 0.15, p.y)))
		elif clear and h > 3.0 and steep < 0.2 and m.g < 0.3 and m.b < 0.4 and gorse_spots.size() < 260 \
				and patchy.get_noise_2d(p.x, p.y + 900.0) > 0.1 and p.distance_to(Vector2(88, 2)) > 34.0 \
				and h > TARN_LEVEL + 0.5 and _apart(gorse_spots, p, 1.8):
			gorse_spots.append(Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.6, 1.3)), Vector3(p.x, h - 0.1, p.y)))
		elif clear and (m.g > 0.35 or rng.randf() < 0.03) and steep < 0.4 and rock_spots.size() < 380 \
				and _apart(rock_spots, p, 2.5):
			var size := rng.randf_range(0.35, 1.0) + pow(rng.randf(), 5.0) * 1.2
			rock_spots.append(Transform3D(turn.scaled(Vector3(size, size * rng.randf_range(0.6, 1.0), size)), Vector3(p.x, h - size * 0.15, p.y)))

	var painted := StandardMaterial3D.new()
	painted.vertex_color_use_as_albedo = true
	painted.vertex_color_is_srgb = true
	painted.roughness = 1.0
	painted.metallic_specular = 0.1
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://island/leaves.gdshader")
	leaves.set_shader_parameter("leaf_cards", _leaf_texture())

	var plants := _group(root, "Plants")
	var rocks := _group(root, "Rocks")
	_scatter(plants, root, "Tree", tree_spots, _tree_mesh(painted, leaves), 0.0)
	_scatter(plants, root, "Gorse", gorse_spots, _gorse_mesh(leaves), 170.0)
	_scatter(rocks, root, "Rock", rock_spots, _rock_mesh(painted), 220.0)
	_add_grass(plants, root, mask)

	var body := StaticBody3D.new()
	body.name = "ObstacleBody"
	_add(root, body, root)
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.32
	trunk.height = 4.0
	for spot in tree_spots:
		_add_obstacle(body, root, trunk, Transform3D(Basis.IDENTITY, spot.origin + Vector3.UP * 1.5))
	for spot in rock_spots:
		var ball := SphereShape3D.new()
		ball.radius = spot.basis.x.length() * 0.85
		_add_obstacle(body, root, ball, Transform3D(Basis.IDENTITY, spot.origin))


func _add_obstacle(body: StaticBody3D, root: Node3D, shape: Shape3D, at: Transform3D) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = at
	_add(body, collision, root)


## Groups copies into 64 m squares, so squares behind the camera are skipped.
func _scatter(parent: Node3D, root: Node3D, label: String, spots: Array[Transform3D], mesh: Mesh, far: float) -> void:
	var squares: Dictionary[Vector2i, Array] = {}
	for spot in spots:
		var key := Vector2i((Vector2(spot.origin.x, spot.origin.z) / 64.0).floor())
		if not squares.has(key):
			squares[key] = []
		squares[key].append(spot)
	for key: Vector2i in squares:
		_add_multimesh(parent, root, "%s_%d_%d" % [label, key.x + 4, key.y + 4], mesh, squares[key], [], far)


func _add_multimesh(parent: Node3D, root: Node3D, label: String, mesh: Mesh, spots: Array, tints: Array, far: float) -> void:
	var centre := Vector3.ZERO
	for spot: Transform3D in spots:
		centre += spot.origin
	centre /= spots.size()
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = not tints.is_empty()
	multimesh.mesh = mesh
	multimesh.instance_count = spots.size()
	for n in spots.size():
		var spot: Transform3D = spots[n]
		spot.origin -= centre
		if tints.is_empty():
			multimesh.set_instance_transform(n, spot)
			continue
		# Grass is most of the island's file. Rounding each tuft by up to
		# three centimetres lets it pack much smaller.
		spot.origin = spot.origin.snapped(Vector3(1.0 / 16.0, 1.0 / 32.0, 1.0 / 16.0))
		multimesh.set_instance_transform(n, spot)
		multimesh.set_instance_color(n, tints[n])
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = multimesh
	instance.position = centre
	instance.visibility_range_end = far
	if not tints.is_empty():
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(parent, instance, root)


func _add_grass(parent: Node3D, root: Node3D, mask: Image) -> void:
	const SQUARE := 16.0
	var mesh := _grass_mesh()
	for sj in int(FULL_SIZE.y / SQUARE):
		for si in int(FULL_SIZE.x / SQUARE):
			var spots := []
			var tints := []
			for n in 620:
				var p := Vector2(si + rng.randf(), sj + rng.randf()) * SQUARE - Vector2.ONE * SIZE / 2.0
				var h := height(p.x, p.y)
				if h < 1.8:
					continue
				if p.x > 40.0 and (town.is_paved(p) or town.is_built(p) or (town.inside_wall(p) and rng.randf() < 0.45)):
					continue
				var m := _mask_at(mask, p)
				var bare := m.r + m.g + m.b * 0.8
				if bare > 0.45 or rng.randf() < bare:
					continue
				var tall := rng.randf_range(0.6, 1.25) * (1.0 + m.b * 0.9) * (1.0 - m.a * 0.25)
				var turn := Basis(Vector3.UP, snappedf(rng.randf(), 1.0 / 16.0) * TAU)
				spots.append(Transform3D(turn.scaled(Vector3(1.0, snappedf(tall, 0.125), 1.0)), Vector3(p.x, h - 0.03, p.y)))
				var tint := Color(0.23, 0.28, 0.16).lerp(Color(0.38, 0.37, 0.24), snappedf(rng.randf(), 0.125))
				tint = tint.lerp(Color(0.44, 0.42, 0.31), snappedf(m.b, 0.125))
				if rng.randf() < m.a * 0.75:
					tint = Color(0.35, 0.26, 0.32).lerp(Color(0.31, 0.25, 0.21), snappedf(rng.randf(), 0.125))
				tints.append(tint)
			if spots.size() > 8:
				# Neighbours in the list that are turned alike also pack smaller.
				var order := range(spots.size())
				order.sort_custom(func(a: int, b: int) -> bool:
					return spots[a].basis.x < spots[b].basis.x if spots[a].basis.x != spots[b].basis.x else spots[a].basis.y.y < spots[b].basis.y.y)
				spots = order.map(func(k: int) -> Transform3D: return spots[k])
				tints = order.map(func(k: int) -> Color: return tints[k])
				_add_multimesh(parent, root, "Grass_%d_%d" % [si, sj], mesh, spots, tints, 52.0)


func _grass_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in 7:
		var angle := blade * TAU / 7.0 + rng.randf()
		var out := Vector3(cos(angle), 0, sin(angle))
		var side := Vector3(-out.z, 0, out.x) * 0.045
		var foot := out * rng.randf_range(0.03, 0.26)
		var tip := foot + out * rng.randf_range(0.08, 0.2) + Vector3.UP * rng.randf_range(0.18, 0.36)
		for corner: Array in [[foot - side, 0.0], [foot + side, 0.0], [tip, 1.0]]:
			tool.set_uv(Vector2(0, corner[1]))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(corner[0])
	var mesh := tool.commit()
	var material := ShaderMaterial.new()
	material.shader = load("res://island/grass.gdshader")
	mesh.surface_set_material(0, material)
	return mesh


## A hawthorn bent over by the sea wind.
func _tree_mesh(bark: Material, leaves: Material) -> ArrayMesh:
	var trunk := MeshKit.new()
	var brown := Color(0.27, 0.22, 0.18)
	trunk.tube([Vector3(0, -0.4, 0), Vector3(0.06, 0.5, 0), Vector3(0.3, 1.4, 0.05), Vector3(0.8, 2.3, 0)],
		[0.3, 0.2, 0.16, 0.1], 7, brown)
	trunk.tube([Vector3(0.28, 1.35, 0.04), Vector3(0.15, 2.0, 0.5), Vector3(0.4, 2.7, 0.8)], [0.12, 0.09, 0.05], 5, brown)
	trunk.tube([Vector3(0.4, 1.6, 0.04), Vector3(1.0, 2.1, -0.5), Vector3(1.7, 2.6, -0.7)], [0.11, 0.08, 0.05], 5, brown)
	var mesh := trunk.commit(null, bark)
	var crown := MeshKit.new()
	var dark := Color(0.13, 0.18, 0.10)
	var light := Color(0.30, 0.33, 0.19)
	for ball: Array in [
		[Vector3(0.7, 3.1, 0.1), Vector3(1.35, 1.15, 1.3), 34], [Vector3(1.75, 3.1, -0.6), Vector3(1.1, 0.8, 1.0), 22],
		[Vector3(0.6, 2.7, 1.0), Vector3(1.0, 0.75, 0.9), 20], [Vector3(1.5, 3.6, 0.4), Vector3(1.1, 0.8, 1.0), 22],
		[Vector3(2.5, 2.9, 0.1), Vector3(0.9, 0.55, 0.8), 14], [Vector3(0.0, 2.6, -0.5), Vector3(0.8, 0.65, 0.8), 14],
	]:
		crown.leaf_cards(ball[0], ball[1], ball[2], 1.15, rng, dark, light)
	return crown.commit(mesh, leaves)


func _gorse_mesh(leaves: Material) -> ArrayMesh:
	var bush := MeshKit.new()
	var dark := Color(0.13, 0.18, 0.09)
	var light := Color(0.35, 0.35, 0.17)
	bush.leaf_cards(Vector3(0, 0.3, 0), Vector3(0.75, 0.7, 0.7), 22, 0.75, rng, dark, light)
	bush.leaf_cards(Vector3(0.6, 0.2, 0.25), Vector3(0.5, 0.45, 0.5), 12, 0.6, rng, dark, light)
	bush.leaf_cards(Vector3(-0.4, 0.2, 0.45), Vector3(0.5, 0.4, 0.45), 12, 0.6, rng, dark, light)
	return bush.commit(null, leaves)


## A spray of small leaves: brightness in the colour, shape in the alpha.
func _leaf_texture() -> Texture2D:
	const N := 128
	var image := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.5, 0.5, 0.5, 0.0))
	for leaf in 75:
		var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 50.0 + Vector2(64, 64)
		var along := Vector2.from_angle(rng.randf() * TAU)
		var shade := rng.randf_range(0.35, 1.0)
		for y in range(maxi(int(at.y) - 11, 0), mini(int(at.y) + 12, N)):
			for x in range(maxi(int(at.x) - 11, 0), mini(int(at.x) + 12, N)):
				var offset := Vector2(x, y) - at
				var reach := Vector2(offset.dot(along) / 10.0, offset.dot(along.orthogonal()) / 5.0).length()
				if reach < 1.0:
					var tone := shade * (0.85 if offset.dot(along.orthogonal()) < 0.0 else 1.0)
					image.set_pixel(x, y, Color(tone, tone, tone, 1.0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _rock_mesh(material: Material) -> ArrayMesh:
	var rock := MeshKit.new()
	rock.blob(Vector3.ZERO, Vector3(1.0, 0.8, 0.85), 0.55, fine, Color(0.15, 0.16, 0.17), Color(0.33, 0.33, 0.31), true)
	return rock.commit(null, material)


# --- Helpers -----------------------------------------------------------------

## Ground height at a world position, matching the two triangles of each square.
func height(x: float, z: float) -> float:
	var gx := clampf((x + SIZE / 2.0) / CELL, 0.0, columns - 1.001)
	var gz := clampf((z + SIZE / 2.0) / CELL, 0.0, VERTS - 1.001)
	return _grid_height(gx, gz)


func _grid_height(gx: float, gz: float) -> float:
	var i := int(gx)
	var j := int(gz)
	var u := gx - i
	var v := gz - j
	var k := j * columns + i
	if u + v <= 1.0:
		return heights[k] + (heights[k + 1] - heights[k]) * u + (heights[k + columns] - heights[k]) * v
	var far := heights[k + columns + 1]
	return far + (heights[k + columns] - far) * (1.0 - u) + (heights[k + 1] - far) * (1.0 - v)


func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - CELL, z) - height(x + CELL, z), CELL * 2.0,
		height(x, z - CELL) - height(x, z + CELL)).normalized()


func _to_world(index: int) -> float:
	return index * CELL - SIZE / 2.0


func _mask_at(mask: Image, p: Vector2) -> Color:
	return mask.get_pixelv(_mask_pixel(p))


func _mask_pixel(p: Vector2) -> Vector2i:
	return Vector2i((p + Vector2.ONE * SIZE / 2.0) * MASK_SCALE).clamp(Vector2i.ZERO, Vector2i(MASK_COLUMNS - 1, MASK_ROWS - 1))


func _path_clear(p: Vector2, distance: float) -> bool:
	var pixel := _mask_pixel(p)
	return path_distance[pixel.y * MASK_COLUMNS + pixel.x] > distance


func _near_building(p: Vector2) -> bool:
	for offset: Vector2 in [Vector2.ZERO, Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
		if town.is_built(p + offset):
			return true
	return false


func _near_wall(p: Vector2) -> bool:
	for n in town.wall.size() - 1:
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, town.wall[n], town.wall[n + 1])) < 6.0:
			return true
	# Keep the way out to the causeway clear.
	return absf(p.y - lerpf(15.0, 40.0, (p.x - 524.0) / 200.0)) < 7.0 and p.x > 520.0


func _apart(spots: Array[Transform3D], p: Vector2, distance: float) -> bool:
	for spot in spots:
		if Vector2(spot.origin.x, spot.origin.z).distance_to(p) < distance:
			return false
	return true


func _group(root: Node3D, label: String) -> Node3D:
	var group := Node3D.new()
	group.name = label
	_add(root, group, root)
	return group


func _add(parent: Node, child: Node, root: Node) -> void:
	parent.add_child(child, true)
	child.owner = root


static func _noise(frequency: float, octaves: int, offset: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = SEED + offset
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	return noise


static func _smooth_max(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (a - b) / k, 0.0, 1.0)
	return lerpf(b, a, h) + k * h * (1.0 - h)


static func _smooth_min(a: float, b: float, k: float) -> float:
	return -_smooth_max(-a, -b, k)
