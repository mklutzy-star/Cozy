class_name BrickSlab
extends Left
## Mud that fire has baked: brick, as far as the mud lay, with every footprint that was in
## it. The print nearest to where it was hit has come loose, and that tile can be taken
## along as proof. See docs/research/leftovers.md.

## It is so many times as thick as the mud was deep, but no thinner and no thicker than this.
const SWELLS := 2.4
const THINNEST := 0.03
const THICKEST := 0.075
## The wet ground round the mud bakes with it, so many squares further out, where it isn't
## this much higher or lower.
const SPREADS := 3
const STEP := 0.12
## Seconds until it doesn't glow any more. The middle is last.
const COOLS := 2.6
## The sole of a print in it, its nails, the side in the sun and the dark side.
const TONES: Array[Color] = [Color("5e281c"), Color("8a3f2b"), Color("d8815c"), Color("35160f")]

## The squares of the mud, in SIDEs of Water, each with the height of the ground and how
## deep it was there.
var squares: Dictionary[Vector2i, Vector2] = {}
var steps: Array[Transform3D] = []
var sides: Array[int] = []

var _skin := ShaderMaterial.new()
var _pressed: MultiMeshInstance3D
var _thick := THINNEST
var _cools: Tween


## Bakes the mud within reach of a place. False if there is hardly any.
static func bake(spot: Acts.Spot, its_reach: float) -> bool:
	var water := Matter.current.water
	var slab := BrickSlab.new()
	slab.squares = water.take_mud(spot.at, its_reach)
	if slab.squares.size() < 6:
		slab.free()
		return false
	water.take_prints(spot.at, its_reach, slab.steps, slab.sides)
	slab.what = "brick"
	slab.reach = its_reach
	slab.high = 0.3
	slab.caster = spot.caster
	slab.position = spot.at
	spot.world.add_child(slab)
	spot.show_own("brick", slab.global_position, slab.half_wide())
	return true


func holds(at: Vector3) -> bool:
	return absf(at.y - global_position.y) < 0.4 and squares.has(Vector2i(floori(at.x / Water.SIDE), floori(at.z / Water.SIDE)))


## How far it goes from its middle, in metres.
func half_wide() -> float:
	return sqrt(squares.size() / PI) * Water.SIDE


func _begin() -> void:
	var deep := 0.0
	for where in squares:
		deep += squares[where].y
	_thick = clampf(deep / squares.size() * SWELLS, THINNEST, THICKEST)
	_close_gaps()
	for n in SPREADS:
		_spread()
	_close_gaps()
	var mesh := _shape()
	var part := MeshInstance3D.new()
	part.mesh = mesh
	_skin.shader = load("res://magic/brick.gdshader")
	_skin.set_shader_parameter("seed", randf() * 40.0)
	_skin.set_shader_parameter("wide", reach)
	part.material_override = _skin
	add_child(part)
	var body := StaticBody3D.new()
	body.collision_layer = Matter.GROUND
	body.collision_mask = 0
	body.set_meta("tags", tags())
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)
	_show_prints()
	var glow := Glow.new(Color("ff8a3c"), 1.6, 3.5)
	glow.position.y = 0.3
	add_child(glow)
	_cools = create_tween()
	_cools.tween_method(func(hot: float) -> void:
		_skin.set_shader_parameter("hot", hot)
		glow.energy = 1.6 * hot, 1.0, 0.0, COOLS)
	_cools.tween_callback(glow.queue_free)
	Matter.current.water.recheck(AABB(global_position, Vector3.ZERO).grow(reach))


## The top of it, at a print or anywhere else on it.
func _top(at: Vector3) -> float:
	var square := Vector2i(floori(at.x / Water.SIDE), floori(at.z / Water.SIDE))
	return (squares[square].x if squares.has(square) else global_position.y) + _thick


func _show_prints() -> void:
	if _pressed:
		_pressed.queue_free()
		_pressed = null
	if steps.is_empty():
		return
	for n in steps.size():
		steps[n].origin.y = _top(steps[n].origin) + 0.006
	_pressed = MudPrints.kept(steps, sides, TONES)
	add_child(_pressed)


## The print nearest to a place comes loose, as a tile that lies in the slab until somebody
## takes it. Null if nobody has walked here.
func loosen(at: Vector3) -> Thing:
	var nearest := -1
	for n in steps.size():
		if nearest < 0 or steps[n].origin.distance_to(at) < steps[nearest].origin.distance_to(at):
			nearest = n
	if nearest < 0:
		return null
	var place := steps[nearest]
	var tile := Items.print_in_brick(sides[nearest] == 1)
	steps.remove_at(nearest)
	sides.remove_at(nearest)
	_show_prints()
	# It has left its shape in the slab.
	_skin.set_shader_parameter("gap", Vector4(place.origin.x - global_position.x, place.origin.z - global_position.z, place.basis.x.x, place.basis.x.z))
	_skin.set_shader_parameter("has_gap", true)
	tile.transform = Transform3D(place.basis, Vector3(place.origin.x, _top(place.origin) + 0.004, place.origin.z))
	Matter.current.add_child(tile)
	return tile


## It crumbles, and what is left goes into the ground.
func _end() -> void:
	if _pressed:
		_pressed.queue_free()
	Matter.current.add_child(Flecks.burst("dust, sand as brick", global_position, reach))
	create_tween().tween_property(self, "position:y", position.y - _thick - 0.05, 1.0).finished.connect(queue_free)


## One square further out all round, on ground that goes on level enough.
func _spread() -> void:
	var more: Dictionary[Vector2i, Vector2] = {}
	for where in squares:
		for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next := where + way
			if squares.has(next) or more.has(next):
				continue
			var at := Vector3((next.x + 0.5) * Water.SIDE, squares[where].x, (next.y + 0.5) * Water.SIDE)
			var ground := Matter.current.ray(at + Vector3.UP * STEP, at + Vector3.DOWN * STEP, Matter.GROUND)
			if ground:
				more[next] = Vector2(ground.position.y, squares[where].y)
	squares.merge(more)


## Mud lies in patches. A square with mud on most sides is brick as well.
func _close_gaps() -> void:
	var more: Dictionary[Vector2i, Vector2] = {}
	for where in squares:
		for x in range(-1, 2):
			for z in range(-1, 2):
				var gap := where + Vector2i(x, z)
				if squares.has(gap) or more.has(gap):
					continue
				var near := 0
				var sum := Vector2.ZERO
				for way in Water.AROUND:
					if squares.has(gap + way):
						near += 1
						sum += squares[gap + way]
				if near >= 5:
					more[gap] = sum / near
	squares.merge(more)


## Where four squares meet is a corner. It is as high as those round it, and thin where some
## are missing, so it comes down to the ground at its edge. COLOR.r says how many are there.
func _shape() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var corners: Dictionary[Vector2i, Vector4] = {}
	for where in squares:
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			if not corners.has(where + corner):
				corners[where + corner] = _corner(where + corner)
	for where in squares:
		# Clockwise from above.
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var at := corners[where + corner]
			tool.set_color(Color(at.w, at.w, at.w))
			tool.set_uv(Vector2(at.x, at.z))
			tool.add_vertex(Vector3(at.x, at.y, at.z))
	tool.generate_normals()
	return tool.commit()


func _corner(corner: Vector2i) -> Vector4:
	var there := 0
	var ground := 0.0
	for off: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		if squares.has(corner + off):
			there += 1
			ground += squares[corner + off].x
	var full := there / 4.0
	return Vector4(corner.x * Water.SIDE - global_position.x, ground / there - global_position.y + _thick * smoothstep(0.3, 0.95, full) + (0.004 if there < 4 else randf_range(-0.004, 0.004)), corner.y * Water.SIDE - global_position.z, full)
