class_name Dune
extends Mound
## Sand that has settled in one place. A dune is gentle on the side where the wind comes from and
## steep behind its crest, with ripples that lie across the wind, and grass holds it. A heap is
## round and as steep as dry sand can lie, and whatever stood there is under it until it goes.
## See docs/research/leftovers.md.

## Sand that is this thick lies there in a heap, in metres.
const HEAPS := 0.3
## A heap is this much wider than it is high, which is as steep as dry sand lies.
const LIES := 1.5
## How far the foot of a dune is from its crest, for each metre that it is wide: on the side of
## the wind, and behind.
const GENTLE := 1.25
const STEEP_SIDE := 0.66
const SIDES := 22
## How far out each ring of a dune is, from the crest to its foot, and those of a heap with how
## high they are.
const RINGS: Array[float] = [0.0, 0.16, 0.36, 0.58, 0.8, 1.0]
const HEAP: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.13, 0.94), Vector2(0.36, 0.69), Vector2(0.6, 0.42), Vector2(0.82, 0.18), Vector2(1.0, 0.0)]
## Seconds that it takes the wind to have it again.
const BLOWN_IN := 0.7
## A little of a heap has run out round its foot: how thick, in metres, and how far.
const THIN := 0.012
const RUNS_OUT := 1.55

## Where the steep side is: the way that the wind goes.
var behind := Vector3.RIGHT
var is_heap := false

## What is under it, and lies still there.
var _under: Array[Thing] = []


## The sand comes down as a dune, which lies as the wind goes.
static func settle(spot: Acts.Spot, with: Dictionary) -> bool:
	var ground := spot.below(6.0)
	if ground.is_empty() or spot.is_open_water():
		return false
	var dune := Dune.new()
	dune.wide = maxf(with.reach, 0.8)
	dune.tall = minf(with.tall, dune.wide * STEEP_SIDE * 0.72)
	dune.behind = Cloud.WIND
	dune._lay(spot, ground)
	return true


## All of it comes down in one heap, over whatever stands there.
static func bury(spot: Acts.Spot, with: Dictionary) -> bool:
	var ground := spot.below(6.0)
	if ground.is_empty() or spot.is_open_water():
		return false
	var heap := Dune.new()
	heap.is_heap = true
	heap.tall = Acts.room_over(ground.position, with.thick, spot.caster, with.reach)
	heap.wide = maxf(with.reach, heap.tall * LIES)
	heap.rises_in = with.get("over", 0.4)
	heap._lay(spot, ground)
	return true


func _lay(spot: Acts.Spot, ground: Dictionary) -> void:
	made_of = ["soil"]
	rider = spot.caster
	position = ground.position
	var paint := ShaderMaterial.new()
	paint.shader = load("res://magic/sand.gdshader")
	paint.set_shader_parameter("seed", randf() * 40.0)
	paint.set_shader_parameter("along", Vector2(behind.x, behind.z))
	paint.set_shader_parameter("ripples", 0.0 if is_heap else 1.0)
	var tones := PackedVector3Array()
	for tone: String in FleckRecipes.TONES.sand:
		tones.append(Vector3(Color(tone).r, Color(tone).g, Color(tone).b))
	paint.set_shader_parameter("tones", tones)
	skin = paint
	spot.raised = self
	spot.world.add_child(self)
	if is_heap:
		Cover.lay(ground.position, "sand", THIN, wide * RUNS_OUT, rises_in, INF)


## The bodies of all dunes this near to a place.
static func near(at: Vector3, reach: float) -> Array[RID]:
	var found: Array[RID] = []
	for one in Mound.all:
		if one is Dune and one.global_position.distance_to(at) < reach + one.wide:
			found.append(one.get_rid())
	return found


func _ready() -> void:
	super()
	if not is_heap:
		return
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or thing.freeze or thing.facts.has("rooted"):
			continue
		var off := thing.middle() - Vector3(global_position.x, top - tall, global_position.z)
		if off.y > -0.3 and off.y < _high_at(Vector2(off.x, off.z).length() / wide) + thing.half_size():
			thing.freeze = true
			_under.append(thing)


## How high the sand of a heap lies, from 0 in its middle to 1 at its foot.
func _high_at(out: float) -> float:
	for n in HEAP.size() - 1:
		if out < HEAP[n + 1].x:
			return tall * remap(out, HEAP[n].x, HEAP[n + 1].x, HEAP[n].y, HEAP[n + 1].y)
	return 0.0


## UV is in metres. UV2.x is how far a place is on the steep side, where no ripples are.
func _shape(part: MeshInstance3D, hull: ConvexPolygonShape3D) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(global_position)
	var crest := Vector3.ZERO if is_heap else -behind * wide * (STEEP_SIDE - GENTLE) * 0.5
	var aside := behind.cross(Vector3.UP)
	var points := PackedVector3Array()
	var steep := PackedFloat32Array()
	for k in RINGS.size():
		for n in SIDES:
			var turn := TAU * n / SIDES
			var out := cos(turn)
			var far := 1.0 if is_heap else 1.0 / sqrt(pow(out / (STEEP_SIDE if out > 0.0 else GENTLE), 2.0) + pow(sin(turn), 2.0))
			var ring := HEAP[k].x if is_heap else RINGS[k]
			var at := crest + (behind * out + aside * sin(turn)) * far * ring * wide * (1.0 + 0.05 * sin(n * 2.4) * ring)
			# Behind the crest it goes straight down, and before it, it is round.
			var lee := 0.0 if is_heap else clampf(out * 1.6, 0.0, 1.0)
			at.y = tall * (HEAP[k].y if is_heap else lerpf(1.0 - pow(ring, 1.7), 1.0 - ring, lee))
			at.y += dice.randf_range(-0.012, 0.012) * float(k > 0 and k < RINGS.size() - 1) - 0.06 * float(k == RINGS.size() - 1)
			points.append(at)
			steep.append(lee * minf(ring * 5.0, 1.0))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for k in RINGS.size() - 1:
		for n in SIDES:
			var next := (n + 1) % SIDES
			for corner: int in [k * SIDES + n, (k + 1) * SIDES + n, (k + 1) * SIDES + next, k * SIDES + n, (k + 1) * SIDES + next, k * SIDES + next]:
				tool.set_uv(Vector2(points[corner].x, points[corner].z))
				tool.set_uv2(Vector2(steep[corner], 0.0))
				tool.add_vertex(points[corner])
	tool.index()
	tool.generate_normals()
	part.mesh = tool.commit()
	hull.points = points


func stands_within() -> float:
	return wide * 0.55


## The wind has it again: it is gone at once, with the sand that lies round it, and what was
## under it is free.
func blow_away() -> void:
	for cover in Cover.all:
		if cover.what == "sand" and cover.global_position.distance_to(global_position) < wide:
			cover.blow_away(BLOWN_IN)
	sinks_in = BLOWN_IN
	Matter.current.add_child(Flecks.burst("dust", Vector3(global_position.x, top - tall, global_position.z), 1.25, Vector3.UP, Cloud.WIND))
	sink()


## The grass on it has burnt or gone, and nothing holds the sand any more. It lies there still.
func lose_grass() -> void:
	what = "earth"


func _exit_tree() -> void:
	super()
	for thing: Variant in _under:
		if is_instance_valid(thing) and (thing as Thing).is_inside_tree():
			(thing as Thing).freeze = false
			(thing as Thing).sleeping = false
	_under.clear()
