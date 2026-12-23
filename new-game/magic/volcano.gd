class_name Volcano
extends Mound
## Lava that Earth has piled up: a small cone of lumps that stuck together while they were hot,
## as the real ones are. It spits for as long as it is hot, and then it stands there as black
## stone. While it is hot it counts as lava. See docs/research/leftovers.md.

const SIDES := 13
## Its rings from the foot up, each with how high it is and how far out, as shares of how tall
## and how wide it is. The last two are inside the mouth.
const RINGS := [[-0.3, 1.02], [0.05, 0.94], [0.3, 0.7], [0.58, 0.5], [0.84, 0.37], [1.0, 0.3], [0.93, 0.2], [0.72, 0.13]]
const MOUTH := 5
## Lumps that stuck to its sides and to its rim.
const LUMPS := 34
## Seconds from its first spit to the next, and until it is cold once it has stopped.
const EVERY := 1.2
const GOES_COLD := 5.0
const SMOKES := 7.0

## Seconds that it goes on.
var spits_for := 20.0
## What it throws out each time, an act of its line, and the place that this is read at.
var throws := {}
var spot: Acts.Spot

var _next := 0.35
var _smoke: Flecks


## The lava at a place piles up. False if there is none, or no room over it.
static func pile_up(at: Acts.Spot, with: Dictionary) -> bool:
	var pool := Mound.molten_at(at.at)
	if pool == null:
		return false
	if pool is Volcano:
		(pool as Volcano).go_on()
		at.raised = pool
		return true
	var its_wide: float = with.get("reach", 0.9)
	var foot := Vector3(pool.global_position.x, pool.top - pool.tall, pool.global_position.z)
	var its_tall := Acts.room_over(foot, with.tall, at.caster, its_wide)
	if its_tall < 0.4:
		at.say("There's no room here", "It can't pile up under a roof this low.")
		return false
	var cone := Volcano.new()
	cone.tall = its_tall
	cone.wide = its_wide
	cone.is_molten = true
	cone.rises_in = 1.5
	cone.rider = at.caster
	cone.position = foot
	cone.spot = at
	at.world.add_child(cone)
	at.raised = cone
	pool.sink()
	return true


## From now on it throws these out each time that it spits: an act of its line, without how
## often and for how long, which the volcano knows itself.
func keep_throwing(from: Acts.Spot, what_out: Dictionary) -> void:
	spot = from
	throws = what_out.duplicate()
	throws.erase("every")
	throws.erase("stays")


## More of it comes up, for as long again.
func go_on() -> void:
	_age = 0.0
	_next = 0.0


func _shape(part: MeshInstance3D, hull: ConvexPolygonShape3D) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(Vector2i(roundi(position.x * 10.0), roundi(position.z * 10.0)))
	var rings: Array[PackedVector3Array] = []
	for n in RINGS.size():
		var row := PackedVector3Array()
		for k in SIDES:
			var out: float = RINGS[n][1] * wide * dice.randf_range(0.9, 1.12)
			var high: float = RINGS[n][0] * tall + (dice.randf_range(-0.05, 0.05) * tall if n > 0 else 0.0)
			row.append(Vector3(cos(TAU * k / SIDES) * out, high, sin(TAU * k / SIDES) * out))
		rings.append(row)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for n in RINGS.size() - 1:
		# In the mouth it is melted, whatever the rest of it is.
		tool.set_uv(Vector2(1.0 if n >= MOUTH else 0.0, 0.0))
		for k in SIDES:
			var next := (k + 1) % SIDES
			for corner: Vector3 in [rings[n][k], rings[n][next], rings[n + 1][k], rings[n][next], rings[n + 1][next], rings[n + 1][k]]:
				tool.add_vertex(corner)
	for k in SIDES:
		tool.set_uv(Vector2(1.0, 0.0))
		for corner: Vector3 in [rings[-1][k], rings[-1][(k + 1) % SIDES], Vector3(0, (RINGS[-1][0] as float) * tall, 0)]:
			tool.add_vertex(corner)
	tool.set_uv(Vector2.ZERO)
	for n in LUMPS:
		var up := dice.randf_range(0.02, 1.0) if n % 3 else 1.0
		var ring := 1
		while ring < MOUTH - 1 and (RINGS[ring + 1][0] as float) < up:
			ring += 1
		var share := inverse_lerp(RINGS[ring][0], RINGS[ring + 1][0], up)
		var out := lerpf(RINGS[ring][1], RINGS[ring + 1][1], share) * wide
		var way := Vector2.from_angle(TAU * dice.randf()) * out
		Shapes.lump(tool, Vector3(way.x, up * tall, way.y), dice.randf_range(0.05, 0.11) * (1.0 + wide * 0.4), dice)
	tool.generate_normals()
	part.mesh = tool.commit()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://magic/volcano.gdshader")
	paint.set_shader_parameter("seed", dice.randf() * 40.0)
	paint.set_shader_parameter("tall", tall)
	skin = paint
	_glow = Glow.new(Color("ff8a3c"), 1.8, 4.5)
	_glow.flickers = true
	_glow.position.y = tall + 0.35
	add_child(_glow)
	var points := PackedVector3Array()
	for n in MOUTH + 1:
		points.append_array(rings[n])
	hull.points = points


func _cool(delta: float) -> void:
	_age += delta
	_since_hot += delta
	var hot := clampf((spits_for + GOES_COLD - _age) / GOES_COLD, 0.0, 1.0)
	(skin as ShaderMaterial).set_shader_parameter("hot", hot)
	_glow.energy = 1.8 * hot
	if hot <= 0.0:
		is_molten = false
		_glow.queue_free()
		_glow = null
		get_tree().create_timer(SMOKES, false).timeout.connect(_stop_smoking)
		return
	if _age > spits_for:
		if _smoke == null:
			_smoke = Flecks.lasting("smoulders", mouth(), 0.75)
			get_parent().add_child(_smoke)
		return
	if _since_hot > 0.4:
		_since_hot = 0.0
		Matter.current.warm(mouth(), wide + 1.0, 0.5)
		for thing: Thing in Matter.current.things.duplicate():
			if thing.is_inside_tree() and not thing.lit and thing.burning < 0.0 and thing.global_position.distance_to(global_position) < wide + thing.half_size() * 0.5:
				Matter.current.heat(thing)
	_next -= delta
	if _next < 0.0 and not _rising:
		_next = EVERY * randf_range(0.8, 1.2)
		_spit()


func mouth() -> Vector3:
	return Vector3(global_position.x, top, global_position.z)


func _spit() -> void:
	get_parent().add_child(Flecks.burst("lava erupts", mouth() + Vector3.DOWN * 0.1, 0.5))
	if throws and is_instance_valid(spot.world):
		LeftActs.throw_it(spot.moved({position = mouth()}), throws)


## Water has come to it: it is black stone at once, all the way through.
func quench() -> void:
	if is_molten:
		_age = maxf(_age, spits_for + GOES_COLD)
		Matter.current.puff(mouth(), Color("eef3f6"), 0.3)


func _stop_smoking() -> void:
	if _smoke:
		_smoke.finish()
		_smoke = null


func _exit_tree() -> void:
	super()
	_stop_smoking()
