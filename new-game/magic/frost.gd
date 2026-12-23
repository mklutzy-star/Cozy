class_name Frost
extends Node3D
## A patch of frost. Fires in it go out, puddles set hard, water in pails and
## jugs freezes, wet things stick where they are, and it is slippery to walk on.
## It thins out by itself, from the rim inwards, and any fire melts it faster.

const STAYS := 30.0
## It is worked out in this many cells across.
const SIDE := 28
## Metres of water in a cell of frost that is one thick.
const HOLDS := 0.00008
## No cell is ever thicker than this.
const THICKEST := 1.4
## How much a fire takes off in a second, right beside it.
const FIRE_MELTS := 1.1
const LOOKS_EVERY := 0.1
## Water that runs onto it sets hard as well. It looks for some this often, in seconds,
## and what it finds stays hard at least this long.
const SETS_EVERY := 0.3
const SETS_FOR := 3.0
## Litres that run off at a time.
const RUNS_OFF := 0.008
## It looks at what is underneath in this many places across.
const BLOCKS := 14

static var all: Array[Frost] = []

var normal := Vector3.UP
var reach := 1.3
var spell: LastingSpell

var _skin := ShaderMaterial.new()
var _spike_skin := ShaderMaterial.new()
var _spikes := MeshInstance3D.new()
var _going := false
var _lie := Basis.IDENTITY
## How thick the frost is in each cell, but for what has worn off everywhere.
var _thick := PackedFloat32Array()
var _worn := 0.0
## How many cells still have some.
var _left := SIDE * SIDE
var _picture := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_R8)
var _texture: ImageTexture
var _since_look := 0.0
var _since_set := 0.0
var _melted := 0.0
var _since_steam := 0.0


static func slippery(at: Vector3) -> bool:
	return all.any(func(frost: Frost) -> bool: return frost.normal.y > 0.7 and frost.thick_at(at) > 0.12)


## True where a patch already lies, so that a touch that is held doesn't lay one on another.
static func covers(at: Vector3, near: float) -> bool:
	return all.any(func(frost: Frost) -> bool: return not frost._going and frost.reach > near * 0.7 and frost.global_position.distance_to(at) < frost.reach * 0.55)


func _ready() -> void:
	all.append(self)
	_lie = Shapes.upright_on(normal)
	var solid := Image.create_empty(BLOCKS, BLOCKS, false, Image.FORMAT_R8)
	for y in BLOCKS:
		for x in BLOCKS:
			var middle := (Vector2(x, y) + Vector2(0.5, 0.5)) / BLOCKS * 2.0 - Vector2.ONE
			solid.set_pixel(x, y, Color.WHITE if _lies_on(middle) else Color.BLACK)
	solid.resize(SIDE, SIDE, Image.INTERPOLATE_NEAREST)
	for y in SIDE:
		for x in SIDE:
			var out_by := _place(x, y).length()
			_thick.append(clampf(1.25 - 0.8 * out_by * out_by + randf_range(-0.12, 0.12), 0.0, THICKEST) if out_by < 1.0 and solid.get_pixel(x, y).r > 0.5 else 0.0)
			_picture.set_pixel(x, y, Color(_thick[-1] / THICKEST, 0, 0))
	_texture = ImageTexture.create_from_image(_picture)
	var sheet := MeshInstance3D.new()
	sheet.mesh = Shapes.drape(global_position, normal, reach, 10)
	_skin.shader = load("res://matter/frost.gdshader")
	_skin.set_shader_parameter("seed", randf() * 20.0)
	_skin.set_shader_parameter("grown", 0.0)
	_skin.set_shader_parameter("thick", _texture)
	sheet.material_override = _skin
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)
	_spikes.mesh = _crystals()
	_spike_skin.shader = load("res://matter/frost_spikes.gdshader")
	_spike_skin.set_shader_parameter("thick", _texture)
	_spikes.material_override = _spike_skin
	_spikes.scale = Vector3.ONE * 0.01
	add_child(_spikes)
	var grow := create_tween().set_parallel()
	grow.tween_method(func(grown: float) -> void: _skin.set_shader_parameter("grown", grown), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	grow.tween_property(_spikes, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.12)
	spell.join(self)
	spell.ended.connect(melt)


func _exit_tree() -> void:
	all.erase(self)


## Whether there is anything under this spot for frost to settle on.
func _lies_on(place: Vector2) -> bool:
	var at := global_position + _lie * Vector3(place.x, 0, place.y) * reach
	return not Matter.current.ray(at + normal * 0.4, at - normal * 0.5, Matter.GROUND | Matter.BIG).is_empty()


## How thick the frost is at a spot, from 0 to a little over 1.
func thick_at(at: Vector3) -> float:
	var off := _lie.inverse() * (at - global_position) / reach
	if absf(off.y) > 0.6 or maxf(absf(off.x), absf(off.z)) >= 1.0:
		return 0.0
	return maxf(_thick[int((off.z * 0.5 + 0.5) * SIDE) * SIDE + int((off.x * 0.5 + 0.5) * SIDE)] - _worn, 0.0)


## Goes at once, wherever it still is.
func melt() -> void:
	if _going:
		return
	_going = true
	if is_instance_valid(spell):
		spell.part(self)
	# What it held frozen thaws from now on.
	Matter.current.water.let_thaw(global_position, reach + 0.2)
	var melting := create_tween().set_parallel()
	melting.tween_method(func(fade: float) -> void: _skin.set_shader_parameter("fade", fade), 1.0, 0.0, 2.0)
	melting.tween_property(_spikes, "scale", Vector3(0.6, 0.01, 0.6), 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	melting.chain().tween_callback(queue_free)


## Something heavy has come down here. It is in splinters, and the ground is bare.
func break_off(at: Vector3, its_reach: float) -> void:
	for y in SIDE:
		for x in SIDE:
			var place := _place(x, y) * reach
			if (global_position + _lie * Vector3(place.x, 0.0, place.y)).distance_to(at) < its_reach * randf_range(0.85, 1.1):
				_thick[y * SIDE + x] = 0.0
				_picture.set_pixel(x, y, Color.BLACK)
	_texture.update(_picture)


func _physics_process(delta: float) -> void:
	if _going or Matter.current.paused:
		return
	# Everywhere the same comes off, so the rim goes first, where it is thinnest.
	var by := THICKEST / spell.lasts * delta
	_worn += by
	_skin.set_shader_parameter("worn", _worn / THICKEST)
	_spike_skin.set_shader_parameter("worn", _worn / THICKEST)
	_melted += _litres(by * _left)
	_since_steam += delta
	_since_look += delta
	if _since_look >= LOOKS_EVERY:
		_melt_by_fires(_since_look)
		_since_look = 0.0
	_since_set += delta
	if _since_set >= SETS_EVERY and not _going:
		_since_set = 0.0
		Matter.current.water.freeze(global_position, reach * 0.9, maxf(spell.left(), SETS_FOR), true)
	if _melted > RUNS_OFF:
		_run_off()


## A fire melts the frost round it, most where it is nearest.
func _melt_by_fires(delta: float) -> void:
	var home := _lie.inverse()
	var melted := 0.0
	for spot in Matter.current.warm_spots:
		var off := home * (Vector3(spot.x, spot.y, spot.z) - global_position)
		if absf(off.y) >= spot.w or Vector2(off.x, off.z).length() > reach + spot.w:
			continue
		# As a circle on the frost, in cells.
		var middle := (Vector2(off.x, off.z) / reach * 0.5 + Vector2(0.5, 0.5)) * SIDE - Vector2(0.5, 0.5)
		var wide := sqrt(spot.w * spot.w - off.y * off.y) / reach * 0.5 * SIDE
		for y in range(maxi(ceili(middle.y - wide), 0), mini(floori(middle.y + wide) + 1, SIDE)):
			for x in range(maxi(ceili(middle.x - wide), 0), mini(floori(middle.x + wide) + 1, SIDE)):
				var n := y * SIDE + x
				var near := 1.0 - middle.distance_to(Vector2(x, y)) / wide
				var before := _thick[n] - _worn
				if near <= 0.0 or before <= 0.0:
					continue
				var after := before - near * FIRE_MELTS * delta
				_thick[n] = maxf(after, 0.0) + _worn if after > 0.0 else 0.0
				_picture.set_pixel(x, y, Color(_thick[n] / THICKEST, 0, 0))
				melted += minf(near * FIRE_MELTS * delta, before)
	if melted > 0.0:
		_texture.update(_picture)
		_melted += _litres(melted)
	_left = 0
	for thick in _thick:
		if thick > _worn:
			_left += 1
	if _left < _thick.size() * 0.015:
		melt()


## What this much frost comes to as water. One cell that is one thick counts as 1.
func _litres(frost: float) -> float:
	return frost * HOLDS * pow(2.0 * reach / SIDE, 2.0) * 1000.0


## What has melted runs off somewhere along an edge, as a drop on the ground.
func _run_off() -> void:
	for attempt in 24:
		var n := randi() % _thick.size()
		var thick := _thick[n] - _worn
		if thick <= 0.0 or thick > 0.25 and attempt < 18:
			continue
		@warning_ignore("integer_division")
		var on := _place(n % SIDE, n / SIDE) * reach
		var there := global_position + _lie * Vector3(on.x, 0.06, on.y)
		# Whatever a fire melts faster than this goes off as steam.
		Matter.current.water.add_drop(there, Vector3.ZERO, minf(_melted, RUNS_OFF))
		_melted = 0.0
		if _since_steam > 0.35 and Matter.current.warmth_at(there) > 0.2:
			_since_steam = 0.0
			Matter.current.puff(there, Color("eef4f7"), 0.16)
		return


## Where a cell is on the patch, from -1 to 1.
static func _place(x: int, y: int) -> Vector2:
	return (Vector2(x, y) + Vector2(0.5, 0.5)) / SIDE * 2.0 - Vector2.ONE


## Leaning spikes of ice, mostly round the rim. UV says which spot of the frost
## each one stands on, and COLOR.a how far up the spike a corner is.
func _crystals() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for n in 15:
		var turn := TAU * n / 15.0 + randf_range(-0.2, 0.2)
		var out := Vector3(cos(turn), 0, sin(turn))
		var tall := randf_range(0.1, 0.3) * minf(reach, 1.3)
		var far := randf_range(0.45, 0.88)
		var at := _lie * out * reach * far
		var hit := Matter.current.ray(global_position + at + normal * 0.4, global_position + at - normal * 0.5, Matter.GROUND | Matter.BIG)
		if hit.is_empty():
			continue
		tool.set_uv(Vector2(out.x, out.z) * far * 0.5 + Vector2(0.5, 0.5))
		at = hit.position - global_position - normal * 0.02
		var up := _lie * Vector3(out.x * 0.5, 1.0, out.z * 0.5).normalized()
		var side := up.cross(_lie * out).normalized()
		var front := side.cross(up)
		var wide := tall * 0.17
		var base: Array[Vector3] = []
		var neck: Array[Vector3] = []
		for k in 5:
			var ring := side * cos(TAU * k / 5.0) + front * sin(TAU * k / 5.0)
			base.append(at + ring * wide)
			neck.append(at + ring * wide * 0.85 + up * tall * 0.68)
		for k in 5:
			var next := (k + 1) % 5
			for corner: Array in [[base[k], 0.0], [neck[k], 0.68], [base[next], 0.0], [base[next], 0.0], [neck[k], 0.68], [neck[next], 0.68], [neck[k], 0.68], [at + up * tall, 1.0], [neck[next], 0.68]]:
				tool.set_color(Color(up.x * 0.5 + 0.5, up.y * 0.5 + 0.5, up.z * 0.5 + 0.5, corner[1]))
				tool.set_uv2(Vector2(tall, 0))
				tool.add_vertex(corner[0])
	return tool.commit()
