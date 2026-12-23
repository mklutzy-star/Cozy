class_name Mound
extends AnimatableBody3D
## Ground that has been asked to rise: a low hump with sides gentle enough to
## walk up. It sinks back after a while. It can also be rock that has just melted.

const WIDE := 1.25
const STAYS := 60.0
const MOST := 14
## No steeper than this, or nobody can walk up it.
const STEEP := 0.38
## Seconds for melted rock to go dark, and for how many of those it still sets things alight.
const COOLS := 10.0
const BURNS := 6.0
## It bubbles for this much of the time that it is hot.
const BUBBLES := 0.7
## Seconds that it takes to spread.
const SPREADS := 1.3
## Seconds until nothing glows on it any more, once water or ice has stopped it.
const GOES_DARK := 0.5

static var all: Array[Mound] = []

## What it counts as for the next element: "earth", or what a spell has made of it.
var what := "earth"
## The tags of the ground that it came out of.
var made_of: Array = ["stone"]
## Matches the ground or floor it comes out of.
var skin: Material
var tall := 0.45
var wide := WIDE
## A pillar has steep sides and a flat top to stand on. `wide` is how far its foot reaches
## from the middle.
var pillar := false
## Seconds that it takes to come up, and to sink back.
var rises_in := 0.7
var sinks_in := 1.5
## It begins at this share of how wide it is, and spreads from there.
var spreads_from := 1.0
var is_molten := false
## Seconds for it to go dark, if it is melted.
var cools_in := COOLS
## What is seen to go on on it while it is melted.
var bubbles: Flecks
## Without one it stays, until there are too many.
var spell: LastingSpell
## Whoever may be standing where it comes up.
var rider: Player
## How high up its top ends.
var top := 0.0

var _rising := true
var _age := 0.0
var _since_hot := 0.0
var _glow: Glow


func _ready() -> void:
	collision_layer = Matter.GROUND
	collision_mask = 0
	sync_to_physics = false
	var part := MeshInstance3D.new()
	var hull := ConvexPolygonShape3D.new()
	_shape(part, hull)
	part.material_override = skin
	add_child(part)
	if spreads_from < 1.0:
		part.scale = Vector3(spreads_from, 1.0, spreads_from)
		create_tween().tween_property(part, "scale", Vector3.ONE, SPREADS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var shape := CollisionShape3D.new()
	shape.shape = hull
	add_child(shape)
	all.append(self)
	if all.size() > MOST:
		# Roots hold a living wall for good.
		for mound: Mound in all.duplicate():
			if mound.what != "living wall":
				mound.sink()
				break
	var foot := position.y
	top = foot + tall
	position.y = foot - tall - 0.1
	if rider:
		add_collision_exception_with(rider)
	_move(foot, rises_in).tween_callback(func() -> void:
		_rising = false
		if rider:
			remove_collision_exception_with(rider))
	if spell:
		spell.join(self)
		spell.ended.connect(sink)


## Raised ground is what it was before, heaped up. Anything else has the tags that the
## magic's own file gives it.
func tags() -> Array:
	if is_molten:
		return Reactions.tags("lava")
	if what == "ice":
		return Reactions.tags("ice")
	return (made_of if what == "earth" else Reactions.tags(what)) + ["heap"] + (["frozen"] if IceCoat.on(self) else [])


## A plant on a living wall has gone. Once nothing grows on it any more, it is a plain
## stone again.
func lose_plant() -> void:
	if is_inside_tree() and Growth.around(global_position + Vector3.UP * tall * 0.5, wide * 0.5).is_empty():
		what = "earth"


## The one that this place is on, or beside. Null if there is none.
static func at_spot(at: Vector3) -> Mound:
	for mound in all:
		var off := at - mound.global_position
		if not mound.is_molten and Vector2(off.x, off.z).length() < mound.wide + 0.1 and off.y > -0.4 and off.y < mound.tall + 0.4:
			return mound
	return null


## Melted rock that this place is on, or beside. Null if there is none.
static func molten_at(at: Vector3) -> Mound:
	for mound in all:
		if mound.is_molten and mound.global_position.distance_to(at) < mound.wide + 0.2:
			return mound
	return null


## Makes what is seen of it, and what is solid. Whatever is a kind of mound has its own.
func _shape(part: MeshInstance3D, hull: ConvexPolygonShape3D) -> void:
	var points := PackedVector3Array()
	var rings: Array = []
	if pillar:
		rings = [[-0.3, wide], [tall * 0.5, wide * 0.87], [tall, wide * 0.82]]
	else:
		tall = minf(tall, wide * STEEP)
		rings = [[-tall * 0.55, wide], [tall * 0.6, wide * 0.66], [tall, wide * 0.4]]
	var sides := 9 if wide < 2.0 else 13 if wide < 4.0 else 17
	for ring: Array in rings:
		for n in sides:
			var out := float(ring[1]) * (1.0 + 0.07 * sin(n * 2.4))
			points.append(Vector3(cos(TAU * n / sides) * out, ring[0], sin(TAU * n / sides) * out))
	points.append(Vector3(0, tall + (0.0 if pillar else 0.02), 0))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for n in sides:
		var next := (n + 1) % sides
		for k in 2:
			for corner: int in [k * sides + n, k * sides + next, (k + 1) * sides + n, k * sides + next, (k + 1) * sides + next, (k + 1) * sides + n]:
				tool.set_uv(_patch(points[corner]))
				tool.add_vertex(points[corner])
		for corner: int in [2 * sides + n, 2 * sides + next, 3 * sides]:
			tool.set_uv(_patch(points[corner]))
			tool.add_vertex(points[corner])
	tool.generate_normals()
	part.mesh = tool.commit()
	if is_molten:
		skin = ShaderMaterial.new()
		(skin as ShaderMaterial).shader = load("res://magic/molten.gdshader")
		(skin as ShaderMaterial).set_shader_parameter("seed", randf() * 40.0)
		_glow = Glow.new(Color("ff8a3c"), 1.6, 3.0 + wide * 1.5)
		_glow.position.y = tall + 0.4
		add_child(_glow)
	hull.points = points


## How far from its middle somebody can stand and still be on top of it.
func stands_within() -> float:
	return wide * 0.8 if pillar else wide * 0.48


## Lifts whoever stands on it. The physics alone would push them aside.
func _physics_process(delta: float) -> void:
	if is_molten and not Matter.current.paused:
		_cool(delta)
	if _rising and _is_on_top(rider):
		_hold_up(rider)


func _is_on_top(someone: Player) -> bool:
	if someone == null:
		return false
	var off := someone.global_position - global_position
	return Vector2(off.x, off.z).length() < stands_within() and off.y < tall + 0.05 and off.y > -0.5


func _hold_up(someone: Player) -> void:
	someone.global_position.y = global_position.y + tall + 0.01
	someone.velocity.y = 0.0


## Something holds it up or turns it. Whoever stands on it goes along.
func carry(to: Transform3D) -> void:
	var rides := _is_on_top(rider)
	var by := to * global_transform.affine_inverse()
	global_transform = to
	if rides:
		var stood := by * rider.global_position
		rider.global_position = Vector3(stood.x, rider.global_position.y, stood.z)
		_hold_up(rider)


func _cool(delta: float) -> void:
	_age += delta
	_since_hot += delta
	var hot := clampf(1.0 - _age / cools_in, 0.0, 1.0)
	(skin as ShaderMaterial).set_shader_parameter("hot", hot)
	if _glow:
		_glow.energy = 1.6 * hot
	if hot <= 0.0:
		is_molten = false
		_glow.queue_free()
		_glow = null
	elif bubbles and _age > cools_in * BUBBLES:
		bubbles.finish()
		bubbles = null
	elif _since_hot > 0.4 and _age < BURNS * cools_in / COOLS:
		_since_hot = 0.0
		Matter.current.warm(global_position, wide + 0.5, 0.5)
		for thing: Thing in Matter.current.things.duplicate():
			if thing.is_inside_tree() and not thing.lit and thing.burning < 0.0 and thing.global_position.distance_to(global_position) < wide * 0.8 + thing.half_size() * 0.5:
				Matter.current.heat(thing)


## Water has come to it: melted rock is stone at once.
func quench() -> void:
	if is_molten:
		_age = cools_in
		if bubbles:
			bubbles.finish(GOES_DARK)
			bubbles = null
		Matter.current.puff(global_position + Vector3.UP * (tall + 0.2), Color("eef3f6"), 0.3)


## It is gone at once, with all that is on it: it has gone up in a bang.
func vanish() -> void:
	if bubbles:
		bubbles.queue_free()
		bubbles = null
	all.erase(self)
	if is_instance_valid(spell):
		spell.part(self)
	queue_free()


## Which bit of ground is painted here, as if the sides were folded out flat.
func _patch(point: Vector3) -> Vector2:
	var flat := Vector2(point.x, point.z)
	return flat + flat.normalized() * (tall - point.y)


func _exit_tree() -> void:
	all.erase(self)


func sink() -> void:
	if not all.has(self):
		return
	all.erase(self)
	if bubbles:
		bubbles.finish()
		bubbles = null
	if is_instance_valid(spell):
		spell.part(self)
	# What grew on it has nothing to stand on any more.
	Growth.clear(global_position + Vector3.UP * tall, wide * 0.8)
	_move(position.y - tall - 0.3, sinks_in).tween_callback(queue_free)


func _move(to: float, seconds: float) -> Tween:
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "position:y", to, seconds).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void: Matter.current.water.recheck(AABB(global_position, Vector3.ZERO).grow(maxf(wide, 1.0))))
	return tween
