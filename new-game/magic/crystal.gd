class_name Crystal
extends Mound
## Crystals of ice that have shot up out of the ground: six-sided columns that stand side
## by side. Those in the middle are level, to stand on, and those round them are shorter
## and pointed. They thaw when their time is up, and at once beside a fire.

const TALL := 1.2
## How much of its reach is level.
const LEVEL := 0.75
## Litres of water that each column leaves, and the most that all of them leave.
const LEAVES := 0.5
const MOST_WATER := 14.0
## Seconds between two looks at how warm it is, and how warm is too warm.
const LOOKS_EVERY := 0.3
const TOO_WARM := 0.3
## The six sides of a column, from one middle to the next.
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]

static var _ice: StandardMaterial3D

var _columns := 0
var _stands := 0.4
var _since_look := 0.0
var _thawed := false


## Makes it brittle, or thaws it: what fire does to ice.
func _ready() -> void:
	pillar = true
	rises_in = 0.22
	what = "ice"
	# It thaws, so nobody is put back on it after they have fallen into deep water.
	set_meta("passing", true)
	super()
	Matter.current.heated.connect(_on_heated)


func _shape(part: MeshInstance3D, hull: ConvexPolygonShape3D) -> void:
	# Wider fields have wider columns, so that there are never too many of them.
	var apart := clampf(0.3 + wide * 0.1, 0.36, 0.8)
	var corner := apart / sqrt(3.0)
	var steps := ceili((wide + apart) / apart) + 1
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(Vector2i(roundi(position.x * 10.0), roundi(position.z * 10.0)))
	# How tall each column is. The level ones are all the same.
	var heights: Dictionary[Vector2i, float] = {}
	var level_to := 0.0
	var rim_to := 0.0
	for r in range(-steps, steps + 1):
		for q in range(-steps, steps + 1):
			var out := (Vector2(q + r * 0.5, r * sqrt(0.75)) * apart).length()
			if out <= maxf(wide * LEVEL, 0.01):
				heights[Vector2i(q, r)] = tall
				level_to = maxf(level_to, out)
			elif out <= wide + apart * 0.62:
				heights[Vector2i(q, r)] = tall * dice.randf_range(0.3, 0.78)
				rim_to = maxf(rim_to, out)
	_columns = heights.size()
	_stands = level_to + apart * 0.5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var tones := FleckRecipes.TONES.ice as Array
	for cell: Vector2i in heights:
		var middle := Vector2(cell.x + cell.y * 0.5, cell.y * sqrt(0.75)) * apart
		var high: float = heights[cell]
		var is_level := high == tall
		# A pointed one leans away from the middle.
		var lean := Vector2.ZERO if is_level else middle.normalized() * high * dice.randf_range(0.08, 0.2)
		var lid := Color(tones[1] as String) if (cell.x - cell.y) % 3 == 0 else Color(tones[2] as String).lerp(Color(tones[1] as String), 0.5)
		var side := Color(tones[2] as String) if is_level else Color(tones[3] as String).lerp(Color(tones[2] as String), dice.randf())
		var foot: Array[Vector3] = []
		var head: Array[Vector3] = []
		for n in 6:
			var round_it := Vector2.from_angle(TAU * (n + 0.5) / 6.0) * corner
			foot.append(Vector3(middle.x + round_it.x, -0.3, middle.y + round_it.y))
			head.append(Vector3(middle.x + lean.x + round_it.x * (1.0 if is_level else 0.72), high, middle.y + lean.y + round_it.y * (1.0 if is_level else 0.72)))
		var tip := Vector3(middle.x + lean.x * 1.3, high + (0.0 if is_level else corner * dice.randf_range(0.5, 1.1)), middle.y + lean.y * 1.3)
		for n in 6:
			var next := (n + 1) % 6
			tool.set_color(lid)
			for point: Vector3 in [head[n], tip, head[next]]:
				tool.add_vertex(point)
			# Between two level ones there is nothing to see.
			if is_level and heights.get(cell + SIDES[next], 0.0) == tall:
				continue
			tool.set_color(side)
			for point: Vector3 in [foot[n], head[n], head[next], foot[n], head[next], foot[next]]:
				tool.add_vertex(point)
	tool.generate_normals()
	part.mesh = tool.commit()
	skin = paint()
	var points := PackedVector3Array()
	for n in 12:
		var out := Vector2.from_angle(TAU * n / 12.0) * _stands
		points.append(Vector3(out.x, -0.3, out.y))
		points.append(Vector3(out.x, tall, out.y))
	hull.points = points
	# The pointed ones round it are in the way, and too low to matter otherwise.
	if rim_to > 0.0:
		var low := CylinderShape3D.new()
		low.radius = rim_to + apart * 0.4
		low.height = tall * 0.3 + 0.3
		var rim := CollisionShape3D.new()
		rim.shape = low
		rim.position.y = low.height * 0.5 - 0.3
		add_child(rim)


## What ice looks like: the tones are in the corners of its mesh.
static func paint() -> StandardMaterial3D:
	if _ice == null:
		_ice = StandardMaterial3D.new()
		_ice.vertex_color_use_as_albedo = true
		_ice.vertex_color_is_srgb = true
		_ice.roughness = 0.35
		_ice.metallic_specular = 0.6
	return _ice


func stands_within() -> float:
	return _stands * 0.95


func _physics_process(delta: float) -> void:
	super(delta)
	if _thawed or Matter.current.paused:
		return
	_since_look += delta
	if _since_look > LOOKS_EVERY:
		_since_look = 0.0
		if Matter.current.warmth_at(global_position + Vector3.UP * tall * 0.5) > TOO_WARM:
			sink()


func _on_heated(at: Vector3) -> void:
	var off := at - global_position
	if not _thawed and Vector2(off.x, off.z).length() < wide + 0.6 and off.y > -0.6 and off.y < tall + 0.8:
		sink()


## It goes to water, which runs off where it stood.
func sink() -> void:
	if _thawed or not all.has(self):
		return
	_thawed = true
	var matter := Matter.current
	var middle := Vector3(global_position.x, top, global_position.z)
	matter.add_child(Flecks.burst("meltwater", middle + Vector3.DOWN * tall * 0.5, clampf(wide, 0.6, 2.0)))
	var litres := minf(_columns * LEAVES, MOST_WATER)
	var drops := clampi(_columns, 4, 24)
	for n in drops:
		var out := Vector2.from_angle(n * 2.4) * sqrt((n + 0.5) / drops) * (wide + 0.2)
		matter.water.add_drop(middle + Vector3(out.x, -tall * 0.4, out.y), Vector3(out.x, 0.6, out.y), litres / drops)
	super()
