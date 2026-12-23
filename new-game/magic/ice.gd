class_name Ice
extends StaticBody3D
## Ice on the sea or the tarn, made of plates that fit together. It spreads from
## where water with wind in it lands, and while the spell goes on it keeps forming
## under the detective's feet, so they can walk across. It melts from its rim
## inwards, and anywhere a fire comes near.

const STAYS := 40.0
## From one plate's middle to the next.
const APART := 0.95
const THICK := 0.14
const MOST := 170
## Ice forms this far round the detective, on water no higher or lower than this.
const ROUND_FEET := 1.9
const STEP := 1.6
const SPREADS := 7.0
## Over the last seconds of the spell its rim starts to go.
const RIM_GOES := 9.0
## Nothing this near to the detective melts before the spell is over.
const SAFE := 1.9
## A plate melts after this many seconds right beside a fire.
const STANDS_FIRE := 0.7
const NEVER := 1.0e6
## Plates that more has frozen on to come up this much higher, in so many seconds.
const COMES_UP := 0.13
const COMES_UP_IN := 0.45

static var current: Ice

var player: Player
var spell: LastingSpell
## How far round the detective it forms.
var round_feet := ROUND_FEET

## Each frozen cell: {n, level, melts, holder, born, touched, warm, more}. Cells lie in a
## honeycomb. `more` is how far a plate has got that something freezes on to, from 0 to 1.
var _plates: Dictionary[Vector2i, Dictionary] = {}
var _free: Array[int] = []
var _many := MultiMesh.new()
var _skin := ShaderMaterial.new()
var _slab := ConvexPolygonShape3D.new()
var _time := 0.0
var _from := Vector3.ZERO
var _reach := 0.0
var _began := 0.0
var _since_look := 0.0
var _since_warm := 0.0
var _carrying := false
## Where more freezes on to it, how far round that and since when, and how thick it is then.
var _thick_at := Vector3.ZERO
var _thick_reach := 0.0
var _thick_since := 0.0
var _thick := THICK


## True where the ice would hold somebody up.
static func holds(at: Vector3) -> bool:
	if current == null:
		return false
	var plate: Dictionary = current._plates.get(_cell(at), {})
	return not plate.is_empty() and absf(plate.level - at.y) < 0.4 and current._time < plate.melts + 0.4


## Water freezes under the detective's feet for as long as this spell goes on. False if
## the ice of an earlier one is still there, or there is no water near enough to freeze.
static func keep_under(someone: Player, clock: LastingSpell, world: Node) -> bool:
	if current and is_instance_valid(current.spell):
		return false
	var ahead := someone.global_position + Vector3(someone.velocity.x, 0, someone.velocity.z) * 0.22
	if absf(Matter.current.water_top(ahead) - ahead.y) > STEP:
		return false
	var ice := Ice.new()
	ice.player = someone
	ice.spell = clock
	world.add_child(ice)
	return true


func _ready() -> void:
	if current:
		current._break_up()
	current = self
	collision_layer = Matter.GROUND
	collision_mask = 0
	set_meta("tags", Reactions.tags("ice sheet"))
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.02
	_skin.shader = load("res://matter/ice.gdshader")
	_many.transform_format = MultiMesh.TRANSFORM_3D
	_many.use_custom_data = true
	_many.mesh = _model()
	_many.instance_count = MOST
	for n in MOST:
		_many.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		_free.append(n)
	var part := MultiMeshInstance3D.new()
	part.multimesh = _many
	part.material_override = _skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(part)
	var corners := PackedVector3Array()
	for corner in 6:
		var out := Vector2.from_angle(TAU * (corner + 0.5) / 6.0) * APART / sqrt(3.0) * 1.05
		corners.append(Vector3(out.x, 0, out.y))
		corners.append(Vector3(out.x, -THICK, out.y))
	_slab.points = corners
	Matter.current.heated.connect(func(at: Vector3) -> void: melt_near(at, 1.1))
	spell.ended.connect(_break_up)


## Freezes the water round a spot, a ring at a time.
func spread(at: Vector3, reach: float) -> void:
	_from = at
	_reach = reach
	_began = _time


## More freezes on to it round a place, until it is so thick there. And it stays so long.
func thicken(at: Vector3, reach: float, deep: float, seconds: float) -> void:
	spread(at, reach)
	_thick_at = at
	_thick_reach = reach
	_thick_since = _time
	_thick = deep
	spell.lasts = maxf(spell.lasts, seconds)
	spell.renew(maxf(seconds - spell.left(), 0.0))


## How far it goes from a place, in metres.
func far_end(at: Vector3) -> float:
	var far := 0.0
	for cell: Vector2i in _plates:
		far = maxf(far, _middle(cell).distance_to(Vector2(at.x, at.z)) + APART)
	return far


## A plate at a time, from the middle outwards.
func _grow_thick(delta: float) -> void:
	for cell: Vector2i in _plates:
		var plate := _plates[cell]
		var away := _middle(cell).distance_to(Vector2(_thick_at.x, _thick_at.z))
		if plate.more >= 1.0 or plate.holder < 0 or away > minf(_thick_reach, (_time - _thick_since) * SPREADS) or _time < plate.born + 0.4:
			continue
		var before := ease(plate.more as float, 0.4) * COMES_UP
		plate.more = minf((plate.more as float) + delta / COMES_UP_IN, 1.0)
		plate.level += ease(plate.more as float, 0.4) * COMES_UP - before
		var at := Vector3(_middle(cell).x, plate.level, _middle(cell).y)
		shape_owner_set_transform(plate.holder, Transform3D(Basis.IDENTITY, at))
		_many.set_instance_transform(plate.n, Transform3D(Basis.from_scale(Vector3(1.0, lerpf(1.0, _thick / THICK, plate.more), 1.0)), at))


## Fire melts the ice round it.
func melt_near(at: Vector3, reach: float) -> void:
	for cell: Vector2i in _plates:
		var plate := _plates[cell]
		if _middle(cell).distance_to(Vector2(at.x, at.z)) < reach and absf(plate.level - at.y) < 1.0:
			_melt(plate, randf_range(0.1, 0.5))


## Something heavy has come down on it: the plates there are gone at once.
func break_near(at: Vector3, reach: float) -> void:
	for cell: Vector2i in _plates:
		var plate := _plates[cell]
		if _middle(cell).distance_to(Vector2(at.x, at.z)) < reach + APART * 0.4 and absf(plate.level - at.y) < 1.0:
			_melt(plate, randf_range(0.0, 0.08))


func _exit_tree() -> void:
	if current == self:
		current = null


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_time += delta
	_skin.set_shader_parameter("now", _time)
	var going := is_instance_valid(spell)
	var far := (_time - _began) * SPREADS
	if going and far < _reach + 1.0:
		_freeze_round(_from, minf(far, _reach), 4)
	_since_look += delta
	if going and _since_look > 0.05:
		_since_look = 0.0
		var feet := player.global_position
		var ahead := feet + Vector3(player.velocity.x, 0, player.velocity.z) * 0.22
		_freeze_round(ahead, round_feet, 5)
	_since_warm += delta
	if _since_warm > 0.2:
		_feel_warmth(_since_warm)
		if going and spell.left() < RIM_GOES:
			_lose_rim()
		_since_warm = 0.0
	if going and _thick_reach > 0.0:
		_grow_thick(delta)
	_melt_old()
	_carry()
	if not going and _plates.is_empty():
		queue_free()


## Freezes up to `most` new plates within reach, nearest first.
func _freeze_round(at: Vector3, reach: float, most: int) -> void:
	var new: Array[Vector2i] = []
	var home := _cell(at)
	var steps := ceili(reach / APART) + 1
	for r in range(-steps, steps + 1):
		for q in range(-steps, steps + 1):
			var cell := home + Vector2i(q, r)
			if _middle(cell).distance_to(Vector2(at.x, at.z)) > reach:
				continue
			if _plates.has(cell):
				# Whatever they stand near stays frozen.
				var plate := _plates[cell]
				if plate.melts > _time + 1.5:
					plate.touched = _time
				continue
			new.append(cell)
	new.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _middle(a).distance_squared_to(Vector2(at.x, at.z)) < _middle(b).distance_squared_to(Vector2(at.x, at.z)))
	for cell in new:
		if most <= 0:
			return
		var spot := _middle(cell)
		var level := Matter.current.water_top(Vector3(spot.x, 0, spot.y))
		if level < -100.0 or absf(level - at.y) > STEP:
			continue
		if not Matter.current.ray(Vector3(spot.x, level + 0.5, spot.y), Vector3(spot.x, level - 0.02, spot.y), Matter.GROUND).is_empty():
			continue
		_add_plate(cell, level)
		most -= 1


func _add_plate(cell: Vector2i, level: float) -> void:
	if _free.is_empty():
		_melt_oldest()
		if _free.is_empty():
			return
	var n: int = _free.pop_back()
	var spot := _middle(cell)
	var at := Vector3(spot.x, level + 0.05, spot.y)
	var holder := create_shape_owner(self)
	shape_owner_add_shape(holder, _slab)
	shape_owner_set_transform(holder, Transform3D(Basis.IDENTITY, at))
	_plates[cell] = {n = n, level = level + 0.05, melts = NEVER, holder = holder, born = _time, touched = _time, warm = 0.0, more = 0.0}
	_many.set_instance_transform(n, Transform3D(Basis.IDENTITY, at))
	_many.set_instance_custom_data(n, Color(_time, NEVER, 0, 0))
	if n % 3 == 0:
		get_parent().add_child(Shapes.sparks(at + Vector3.UP * 0.05, Color("f2fbff"), 5, 1.1, 0.6, 0.026, 2.0))
	if n % 7 == 0:
		get_parent().add_child(Shapes.smoke(at + Vector3.UP * 0.1, Color("e6f2f8"), 2, 0.5, 0.25, 1.6))


func _melt(plate: Dictionary, after: float) -> void:
	if plate.melts < _time + after:
		return
	plate.melts = _time + after
	_many.set_instance_custom_data(plate.n, Color(plate.born, plate.melts, 0, 0))


func _melt_oldest() -> void:
	var oldest: Dictionary = {}
	for cell: Vector2i in _plates:
		var plate := _plates[cell]
		if plate.melts > _time + 100.0 and (oldest.is_empty() or plate.touched < oldest.touched):
			oldest = plate
	if oldest and oldest.touched < _time - 1.0:
		_melt(oldest, 0.0)


## Lets go of plates that have melted, and keeps some free for the next steps.
func _melt_old() -> void:
	for cell: Vector2i in _plates.keys():
		var plate := _plates[cell]
		if plate.holder >= 0 and _time > plate.melts + 0.4:
			remove_shape_owner(plate.holder)
			plate.holder = -1
			Matter.current.stir(Vector3(_middle(cell).x, plate.level, _middle(cell).y), APART * 1.6)
		if _time > plate.melts + 1.6:
			_many.set_instance_transform(plate.n, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			_free.append(plate.n)
			_plates.erase(cell)
	if _free.size() < 14 and is_instance_valid(spell):
		_melt_oldest()


## How far a plate's middle is from the detective, over the ice.
func _from_feet(cell: Vector2i) -> float:
	return _middle(cell).distance_to(Vector2(player.global_position.x, player.global_position.z))


## Beside a fire it goes soft, and then it melts.
func _feel_warmth(delta: float) -> void:
	for spot in Matter.current.warm_spots:
		var at := Vector3(spot.x, spot.y, spot.z)
		var steps := ceili(spot.w / APART)
		for r in range(-steps, steps + 1):
			for q in range(-steps, steps + 1):
				var cell := _cell(at) + Vector2i(q, r)
				var plate: Dictionary = _plates.get(cell, {})
				if plate.is_empty() or plate.melts < NEVER or _from_feet(cell) < SAFE:
					continue
				var middle := Vector3(_middle(cell).x, plate.level, _middle(cell).y)
				plate.warm += maxf(1.0 - middle.distance_to(at) / spot.w, 0.0) * delta
				if plate.warm > STANDS_FIRE:
					_melt(plate, randf_range(0.3, 1.0))
					Matter.current.puff(middle + Vector3.UP * 0.05, Color("eef4f7"), 0.2)


## Now and then a plate on the open side of the ice melts by itself.
func _lose_rim() -> void:
	for cell: Vector2i in _plates:
		var plate := _plates[cell]
		if plate.melts < NEVER or _from_feet(cell) < SAFE or randf() > 0.07:
			continue
		for way: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]:
			if not _plates.has(cell + way):
				_melt(plate, randf_range(1.8, 2.4))
				break


## The rest goes from the outside in, and what the detective stands on goes last.
func _break_up() -> void:
	var farthest := 1.0
	for cell: Vector2i in _plates:
		farthest = maxf(farthest, _from_feet(cell))
	for cell: Vector2i in _plates:
		_melt(_plates[cell], lerpf(5.0, 1.8, _from_feet(cell) / farthest) + randf_range(-0.3, 0.3))


## Ice that forms round somebody wading lifts them out of the water.
func _carry() -> void:
	var feet := player.global_position
	var plate: Dictionary = _plates.get(_cell(feet), {})
	var below: bool = not plate.is_empty() and plate.holder >= 0 and feet.y < plate.level - 0.01 and feet.y > plate.level - 1.5
	if below != _carrying:
		_carrying = below
		if below:
			player.add_collision_exception_with(self)
		else:
			player.remove_collision_exception_with(self)
			player.velocity.y = 0.0
	if below:
		player.velocity.y = 2.4


# --- The honeycomb -------------------------------------------------------------

static func _middle(cell: Vector2i) -> Vector2:
	return Vector2(APART * (cell.x + cell.y * 0.5), APART * sqrt(3.0) / 2.0 * cell.y)


static func _cell(at: Vector3) -> Vector2i:
	var r := at.z / (APART * sqrt(3.0) / 2.0)
	var q := at.x / APART - r * 0.5
	# The nearest of the cells round about.
	var best := Vector2i(roundi(q), roundi(r))
	var least := INF
	for dr in [-1, 0, 1]:
		for dq in [-1, 0, 1]:
			var cell := Vector2i(roundi(q) + dq, roundi(r) + dr)
			var off := _middle(cell).distance_squared_to(Vector2(at.x, at.z))
			if off < least:
				least = off
				best = cell
	return best


## A slab with six sides. UV.x is 0 in the middle and 1 at the rim.
static func _model() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 6:
		var a := Vector2.from_angle(TAU * (n + 0.5) / 6.0) * APART / sqrt(3.0)
		var b := Vector2.from_angle(TAU * (n + 1.5) / 6.0) * APART / sqrt(3.0)
		tool.set_normal(Vector3.UP)
		for corner: Array in [[Vector3.ZERO, 0.0], [Vector3(a.x, 0, a.y), 1.0], [Vector3(b.x, 0, b.y), 1.0]]:
			tool.set_uv(Vector2(corner[1], 0))
			tool.add_vertex(corner[0])
		var out := (a + b).normalized()
		tool.set_normal(Vector3(out.x, 0, out.y))
		tool.set_uv(Vector2(1, 0))
		var down := Vector3.DOWN * THICK
		for corner: Vector3 in [Vector3(a.x, 0, a.y), Vector3(a.x, 0, a.y) + down, Vector3(b.x, 0, b.y), Vector3(b.x, 0, b.y), Vector3(a.x, 0, a.y) + down, Vector3(b.x, 0, b.y) + down]:
			tool.add_vertex(corner)
	return tool.commit()
