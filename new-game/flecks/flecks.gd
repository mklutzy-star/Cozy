class_name Flecks
extends Node3D
## An effect in the pixel style: squares that lie on one grid, in flat tones, drawn anew
## twelve times a second. The graphics chip works out what each square does from how it
## begins, and every effect of one kind shares the same squares. So playing one costs a
## node and one or two draws, however many squares it has.
##
## What there is to play is in FleckRecipes. Each is a list of layers, and a layer is one
## sort of square: how many, where they begin, which way they go, how they look.
##
##     Flecks.burst("blast", at)                 frees itself when it is over
##     Flecks.lasting("fire", at)                goes on until `finish`
##     Flecks.between("bolt", hand, target)      from one place to another

const SHADER := preload("flecks.gdshader")
const PIXEL := 0.04
const DRAWINGS := 12.0
## What the shader reads as KIND.
const LIES := 16
const WHIRLS := 32
const IS_RIM := 64
const BOLT := 128
const GOES_ON := 256
const WEARS := 512
const CRAWLS := 1024
const FIELD := 2048
const NEVER := 10000.0
## More squares than this in one effect are more than anybody could tell apart.
const MOST := 1200

## The clock of all effects, in seconds. It stands still while the game does.
static var now := 0.0

static var _made: Dictionary[String, Array] = {}
static var _flat: ShaderMaterial
static var _solid: ShaderMaterial
static var _quad: QuadMesh
static var _cube: BoxMesh

var recipe := ""
## Seconds until it is over. Something that goes on has INF until `finish`.
var lasts := 0.0
## Where a bolt ends.
var far_end := Vector3.BACK
## How fast it goes now, for what it leaves behind.
var going := Vector3.ZERO

var _parts: Array[MultiMeshInstance3D] = []
var _born := 0.0
var _longest := 0.0
var _big := 1.0
var _seen := 0.0


## Once a frame, for all of them.
static func tick(delta: float) -> void:
	set_clock(now + delta)


static func set_clock(seconds: float) -> void:
	now = seconds
	for skin in [_flat, _solid]:
		if skin:
			skin.set_shader_parameter("now", now)


## Plays something once. `up` is which way it goes off, and `ahead` where it is heading.
static func burst(what: String, at: Vector3, big := 1.0, up := Vector3.UP, ahead := Vector3.BACK) -> Flecks:
	return _play(what, at, big, up, ahead)


## Plays something that goes on until `finish`.
static func lasting(what: String, at: Vector3, big := 1.0, ahead := Vector3.BACK) -> Flecks:
	return _play(what, at, big, Vector3.UP, ahead)


## Plays something that joins two places.
static func between(what: String, from: Vector3, to: Vector3, big := 1.0) -> Flecks:
	var made := _play(what, from, big, Vector3.UP, Vector3.BACK)
	made.far_end = to - from
	return made


## Makes the squares of one effect ahead of time, for the loading screen to go through all
## of FleckRecipes.names(), one each frame. Without it the first time costs a few milliseconds.
static func prepare(what: String, big := 1.0) -> void:
	_squares_of(what, big)


## Squares that stick to these places, such as frost, pollen or snow on a thing. They
## belong to one thing only, so nothing is shared. `at` is the middle, and the places are
## from there.
static func cover(places: PackedVector3Array, tones: String, wide := 2.0, at := Vector3.ZERO, picture := "") -> Flecks:
	var made := _play("cover", at, 1.0, Vector3.UP, Vector3.BACK)
	if _flat == null:
		_make_skins()
	var rows := PackedFloat32Array()
	var row: float = FleckRecipes.ROWS.find(tones) + 0.2
	for n in mini(places.size(), MOST):
		_add_square(rows, Vector3.ZERO, 1.0, 0.004 * (n * 73 % 200), 0.0, 0.0, NEVER, 0.0, places[n], Vector2(wide, wide), row, (n * 7 % 10) * 0.3 - 0.6, Vector3.ZERO, GOES_ON + FleckRecipes.PICTURES.find(picture) + 1)
	made.set_meta("rows", rows)
	return made


static func _play(what: String, at: Vector3, big: float, up: Vector3, ahead: Vector3) -> Flecks:
	var made := Flecks.new()
	made.recipe = what
	made._big = big
	made.top_level = true
	made.position = at
	var level := Vector3(ahead.x, 0.0, ahead.z)
	var yaw := Quaternion(Vector3.UP, atan2(level.x, level.z)) if level.length() > 0.01 else Quaternion.IDENTITY
	made.set_meta("turned", (Quaternion(Vector3.UP, up) if up.dot(Vector3.UP) < 0.999 else Quaternion.IDENTITY) * yaw)
	return made


func _ready() -> void:
	_born = now
	_seen = now
	for part: Array in [[_fill(get_meta("rows"), false), false, 1.0]] if has_meta("rows") else _squares_of(recipe, _big):
		var drawn := MultiMeshInstance3D.new()
		drawn.multimesh = part[0]
		drawn.material_override = _solid if part[1] else _flat
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drawn.top_level = true
		drawn.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(drawn)
		drawn.global_transform = Transform3D.IDENTITY
		var turned: Quaternion = get_meta("turned")
		drawn.set_instance_shader_parameter("turned", Vector4(turned.x, turned.y, turned.z, turned.w))
		drawn.set_instance_shader_parameter("born", _born)
		drawn.set_instance_shader_parameter("far_end", far_end)
		_parts.append(drawn)
		_longest = maxf(_longest, part[2])
	lasts = INF if has_meta("rows") or FleckRecipes.goes_on(recipe) else _longest
	_follow()


func _process(_delta: float) -> void:
	if lasts < INF and going != Vector3.ZERO:
		# It has struck something. What it left on its way stays there, so the place that
		# this is reckoned from has to move on.
		global_position += going * (now - _seen)
	_seen = now
	_follow()
	if now - _born > lasts:
		queue_free()


## It goes along with whoever moves it.
func _follow() -> void:
	var reach := FleckRecipes.reach_of(recipe) * maxf(_big, 1.0) + far_end.length()
	for drawn in _parts:
		drawn.set_instance_shader_parameter("middle", global_position)
		drawn.set_instance_shader_parameter("going", going)
		drawn.custom_aabb = AABB(global_position - Vector3.ONE * reach, Vector3.ONE * reach * 2.0)


## The whole of it is turned this way from now on, as what it sticks to turns.
func turn(way: Quaternion) -> void:
	for drawn in _parts:
		drawn.set_instance_shader_parameter("turned", Vector4(way.x, way.y, way.z, way.w))


## No new squares from now on. Those that are there live out their time, or are gone after
## so many seconds.
func finish(within := INF) -> void:
	if lasts == INF:
		for drawn in _parts:
			drawn.set_instance_shader_parameter("ends", now)
		lasts = now - _born + _longest
	if now - _born + within < lasts:
		for drawn in _parts:
			drawn.set_instance_shader_parameter("all_gone", now + within)
		lasts = now - _born + within


# --- How the squares are made ---------------------------------------------------------------

## [squares, are they cubes, seconds until the last is gone] for each draw it takes. They
## are made once, the first time or while the game starts, and shared after that.
static func _squares_of(what: String, big: float) -> Array:
	var size := snappedf(big, 0.25)
	var key := "%s %.2f" % [what, size]
	if not _made.has(key):
		_made[key] = _make(what, size)
	return _made[key]


static func _make(what: String, big: float) -> Array:
	if _flat == null:
		_make_skins()
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(what)
	var out := []
	for solid: bool in [false, true]:
		var rows := PackedFloat32Array()
		var longest := 0.0
		for layer: Dictionary in FleckRecipes.of(what):
			if layer.get("solid", false) == solid:
				longest = maxf(longest, _add_layer(rows, layer, big, dice))
		if rows.is_empty():
			continue
		out.append([_fill(rows, solid), solid, longest])
	return out


static func _fill(rows: PackedFloat32Array, solid: bool) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = (_cube as Mesh) if solid else (_quad as Mesh)
	@warning_ignore("integer_division")
	many.instance_count = rows.size() / 20
	many.buffer = rows
	return many


static func _make_skins() -> void:
	_quad = QuadMesh.new()
	_cube = BoxMesh.new()
	_flat = ShaderMaterial.new()
	_flat.shader = SHADER
	_flat.set_shader_parameter("palette", FleckRecipes.palette())
	_flat.set_shader_parameter("pictures", FleckRecipes.pictures())
	_flat.set_shader_parameter("drawings", DRAWINGS)
	_solid = _flat.duplicate()
	_solid.set_shader_parameter("is_solid", true)
	set_clock(now)


## Adds the squares of one layer. Returns when the last of them is gone.
static func _add_layer(rows: PackedFloat32Array, layer: Dictionary, big: float, dice: RandomNumberGenerator) -> float:
	# A bigger one has more squares, not bigger ones: a pixel is a pixel.
	var many := mini(roundi(layer.get("many", 20) * (lerpf(1.0, big * big, 0.8) if layer.get("grows", true) else 1.0)), MOST)
	var pictures: Array = layer.picture if layer.get("picture") is Array else [layer.get("picture", "")]
	var kind := 0
	kind |= LIES if layer.get("lies", false) else 0
	kind |= WHIRLS if layer.has("whirl") else 0
	kind |= GOES_ON if layer.get("goes_on", false) else 0
	kind |= WEARS if layer.get("wears", false) else 0
	kind |= BOLT if layer.has("bolt") else 0
	kind |= CRAWLS if layer.has("crawl") else 0
	kind |= FIELD if layer.has("field") else 0
	var row: float = FleckRecipes.ROWS.find(layer.tones) + clampf(float(layer.get("darkens", 0.0)) + 2.0, 0.0, 9.9) / 10.0
	var tone := _pair(layer.get("tone", 0.0))
	var wide := _pair(layer.get("wide", [2, 1]))
	var life := _pair(layer.get("life", 0.5))
	var last := 0.0
	var tail: int = layer.get("tail", 1)
	if layer.has("twin"):
		# Layers with the same number here go the same way: a lump, and the fire behind it.
		dice = RandomNumberGenerator.new()
		dice.seed = layer.twin
	# How much narrower the quickest of them are.
	var tapers: float = layer.get("tapers", 0.0)
	if layer.has("spikes"):
		return _add_spikes(rows, layer, big, row, kind, dice)
	for n in many:
		var from: Vector3
		var speed: Vector3
		var born: float = layer.get("at", 0.0) + (float(n) / many if layer.get("even", false) else dice.randf()) * float(layer.get("over", 0.0))
		var lives := maxf(dice.randf_range(life.x, life.y), 0.05)
		var drag: float = layer.get("drag", 0.0)
		var falls: float = layer.get("falls", 0.0)
		var lands := NEVER
		var quick := 0.0
		var wind := Vector3.ZERO
		if layer.has("field"):
			# [how far out, lines, dashes in each, how often a second they run all along it, how many
			# times taller].
			var facts: Array = layer.field
			var line := n % int(facts[1])
			@warning_ignore("integer_division")
			var place := float(n / int(facts[1])) / (many / float(facts[1])) * float(facts[2])
			# 0 at the head of a dash and 1 at its end. Without dashes it is a whole line of dots.
			quick = fmod(place, 1.0)
			var dash := 0.62 if facts[3] != 0.0 else 1.0
			speed = Vector3((floorf(place) + (1.0 - quick if facts[3] >= 0.0 else quick) * dash) / float(facts[2]) + line * 0.37, facts[3], 0.0)
			from = Vector3(float(facts[0]) * big * (0.72 if line % 2 == 1 else 1.0), TAU * line / float(facts[1]), facts[4])
		elif layer.has("bolt") or layer.has("crawl"):
			# [how far astray, kinks, forks], or [how far off, kinks, lines, how long].
			var facts: Array = layer.get("bolt", layer.get("crawl"))
			var line := n % int(facts[2] + 1) if layer.has("bolt") else n % int(facts[2])
			if layer.has("bolt"):
				# The main line has as many squares as all its forks together.
				@warning_ignore("integer_division")
				line = 0 if n % 2 == 0 else 1 + (n / 2) % maxi(int(facts[2]), 1)
				var lines := maxi(int(facts[2]), 1)
				@warning_ignore("integer_division")
				var share := float(n / 2) / (many / 2.0) if line == 0 else float(n / 2 / lines) / (many / 2.0 / lines)
				var fork := RandomNumberGenerator.new()
				fork.seed = line * 97 + 5
				speed = Vector3(share, fork.randf_range(0.2, 0.8), 0.0 if line == 0 or facts[2] < 1 else fork.randf_range(0.12, 0.3))
				from = Vector3(facts[0], facts[1], line)
			else:
				@warning_ignore("integer_division")
				speed = Vector3(float(n / int(facts[2])) / (many / float(facts[2])), 0.0, facts[3])
				from = Vector3(facts[0] * big, facts[1], line)
		else:
			from = _place(layer, big, n, many, dice)
			var ahead := _way(layer, from, dice)
			var fast := _pair(layer.get("speed", 0.0))
			var lift := _pair(layer.get("lift", 0.0))
			quick = dice.randf()
			if layer.get("shape", "") == "rays":
				quick = from.length() / maxf(float(layer.reach) * big, 0.01)
			elif layer.get("shape", "") == "jets" and not layer.get("even", false):
				# Those of one jet go the same way, each a little faster than the one before.
				@warning_ignore("integer_division")
				quick = float(n / int(layer.jets)) / maxf(many / float(layer.jets) - 1.0, 1.0)
			elif layer.get("shape", "") == "comets":
				# From the head of each to the end of its tail.
				@warning_ignore("integer_division")
				quick = float(n / int(layer.comets)) / maxf(many / float(layer.comets) - 1.0, 1.0)
			var up := lerpf(lift.x, lift.y, quick if layer.get("shape", "") == "jets" else dice.randf())
			speed = ahead * lerpf(fast.x, fast.y, quick) * lerpf(1.0, big, 0.6) + Vector3.UP * up
			if layer.has("pinch"):
				# Drawn towards the middle, as a flame is.
				speed -= Vector3(from.x, 0.0, from.z) * float(layer.pinch) / lives
			if layer.get("way", "") == "in":
				speed = -from / lives
			from.y += layer.get("low", 0.0) * big
			if layer.has("front"):
				# It spreads: what is further off begins later.
				born += Vector2(from.x, from.z).length() / float(layer.front)
			if falls > 0.0 or speed.y < 0.0:
				lands = _lands(from.y, speed.y, drag, falls, lives * 1.2)
			if layer.has("whirl"):
				wind = Vector3(layer.get("widens", 0.0), layer.whirl, 0.0)
			elif layer.has("curl"):
				# In as many lines as the third number says, or each in its own way.
				wind = Vector3(layer.curl[0], layer.curl[1], TAU * (n % int(layer.curl[2])) / float(layer.curl[2]) if layer.curl.size() > 2 else dice.randf() * TAU)
		var off := minf(Vector2(from.x, from.z).length() / maxf(float(layer.get("reach", 0.3)) * big, 0.01), 1.0)
		if layer.get("shape", "") == "arc":
			tone = Vector2(n % 5 - 1.0, n % 5 - 1.0)
		var drawn: int = kind + FleckRecipes.PICTURES.find(pictures[n % pictures.size()]) + 1
		var shade := dice.randf_range(tone.x, tone.y) + float(layer.get("outer", 0.0)) * off + float(layer.get("quick", 0.0)) * quick
		if layer.has("bands"):
			# Stripes that wind round it: [how many, how steep].
			shade += 1.3 * sin(atan2(from.z, from.x) * float(layer.bands[0]) - from.y * float(layer.bands[1]))
		if layer.get("goes_on", false):
			var lines := maxi(int(layer.curl[2]) if layer.has("curl") and layer.curl.size() > 2 else 1, 1)
			@warning_ignore("integer_division")
			born = layer.get("at", 0.0) + lives * (float(n / lines) / (many / lines) if layer.get("even", false) else dice.randf())
			if layer.has("groups"):
				# As many rings of them as this, one after the other.
				born = layer.get("at", 0.0) + lives * float(n % int(layer.groups)) / float(layer.groups)
			if layer.has("whirl") and layer.get("even", false):
				# Those that begin later are further round, so together they are a coil.
				wind.z = -TAU * float(layer.get("winds", layer.whirl)) * born
		for k in tail:
			var later: float = born + k * float(layer.get("gap", 0.02))
			var less := (1.0 - 0.75 * k / tail) * (1.0 - tapers * quick)
			_add_square(rows, speed, lives, later, drag, falls, lands, layer.get("springs", 0.0), from, Vector2(maxf(wide.x * less, 1.0), wide.y * less), row, shade + k * float(layer.get("tail_darkens", 0.0)), wind, drawn)
			if layer.has("rim"):
				_add_square(rows, speed, lives, later, drag, falls, lands, layer.get("springs", 0.0), from, Vector2(maxf(wide.x * less, 1.0), wide.y * less), row, shade, wind, drawn | IS_RIM)
			# What goes on has begun again and again. After `finish` only this life is left of it.
			last = maxf(last, (0.0 if layer.get("goes_on", false) else later) + lives)
	return last


## Crystals or stems that shoot up out of the ground: [how many, shortest, tallest, how far
## they lean out, pixels wide at the foot]. Each is light on one side and dark on the other.
static func _add_spikes(rows: PackedFloat32Array, layer: Dictionary, big: float, row: float, kind: int, dice: RandomNumberGenerator) -> float:
	var facts: Array = layer.spikes
	var life := _pair(layer.get("life", 1.0))
	var last := 0.0
	for n in roundi(facts[0] * lerpf(1.0, big, 0.8)):
		var angle := n * 2.4 + dice.randf_range(-0.3, 0.3)
		var off := sqrt((n + 0.2) / facts[0]) * float(layer.get("reach", 0.5)) * big
		var foot := Vector3(cos(angle) * off, 0.0, sin(angle) * off)
		var near := 1.0 - off / maxf(float(layer.get("reach", 0.5)) * big, 0.01)
		var tall := lerpf(facts[1], facts[2], clampf(near + dice.randf_range(-0.25, 0.25), 0.0, 1.0)) * big
		var axis := (Vector3.UP + Vector3(foot.x, 0.0, foot.z).normalized() * float(facts[3]) * (1.0 - near) * dice.randf_range(0.6, 1.3)).normalized()
		var side := axis.cross(Vector3(0.94, 0.0, 0.34)).normalized()
		var born: float = layer.get("at", 0.0) + off / float(layer.get("front", 6.0))
		var lives := dice.randf_range(life.x, life.y)
		var steps := maxi(int(tall / PIXEL * 0.75), 3)
		for k in steps:
			var t := float(k) / (steps - 1)
			# Straight up to the shoulder, and then a point.
			var wide: float = facts[4] * (1.0 if t < 0.55 else (1.0 - t) / 0.45) * lerpf(0.75, 1.15, near)
			for facet in 3:
				var at := foot + axis * tall * t + side * (facet - 1) * wide * PIXEL * 0.34
				var later: float = born + 0.16 * t * t
				var pixels := maxf(wide * 0.42, 1.0)
				if facet != 1 and wide < 2.0:
					continue
				_add_square(rows, Vector3.ZERO, lives, later, 0.0, 0.0, NEVER, 0.0, at, Vector2(pixels, pixels), row, [0.0, 1.0, 2.2][facet] + (0.6 if t < 0.2 else 0.0) - (0.6 if t > 0.9 else 0.0), Vector3.ZERO, kind)
				_add_square(rows, Vector3.ZERO, lives, later, 0.0, 0.0, NEVER, 0.0, at, Vector2(pixels, pixels), row, 0.0, Vector3.ZERO, kind | IS_RIM)
				last = maxf(last, (0.0 if layer.get("goes_on", false) else later) + lives)
	return last


static func _add_square(rows: PackedFloat32Array, speed: Vector3, lives: float, born: float, drag: float, falls: float, lands: float, springs: float, from: Vector3, wide: Vector2, row: float, tone: float, wind: Vector3, kind: int) -> void:
	rows.append_array([
		speed.x, lives, falls, from.x,
		speed.y, born, lands, from.y,
		speed.z, drag, springs, from.z,
		wide.x, wide.y, row, tone,
		wind.x, wind.y, wind.z, kind,
	])


## Where a square begins.
static func _place(layer: Dictionary, big: float, n: int, many: int, dice: RandomNumberGenerator) -> Vector3:
	var reach: float = layer.get("reach", 0.0) * big
	var hollow: float = layer.get("hollow", 0.0)
	var angle := dice.randf() * TAU
	var at := Vector3.ZERO
	match layer.get("shape", "ball") as String:
		"ball":
			at = Vector3(dice.randfn(), dice.randfn(), dice.randfn()).normalized() * reach * lerpf(hollow, 1.0, pow(dice.randf(), 0.4))
			at.y *= layer.get("flat", 1.0)
		"disc":
			at = Vector3(cos(angle), 0.0, sin(angle)) * reach * sqrt(lerpf(hollow * hollow, 1.0, dice.randf()))
		"ring":
			angle = TAU * (n + dice.randf_range(-0.3, 0.3)) / many
			at = Vector3(cos(angle), 0.0, sin(angle)) * reach
		"comets":
			# Arcs of a ring, each as long as `arc`, at its own height. A whirl takes them round.
			var comet := n % int(layer.comets)
			@warning_ignore("integer_division")
			angle = comet * 2.4 - signf(layer.get("whirl", 1.0)) * float(layer.arc) * float(n / int(layer.comets)) / maxf(many / float(layer.comets) - 1.0, 1.0)
			at = Vector3(cos(angle), 0.0, sin(angle)) * reach * (1.0 - 0.06 * (comet % 4))
			at.y = float(layer.get("tall", 0.0)) * big * fposmod(comet * 0.618 + 0.1, 1.0)
			return at
		"jets":
			# A few places round a ring, with many squares in each.
			angle = TAU * (n % int(layer.jets)) / float(layer.jets) + 0.3
			at = Vector3(cos(angle), 0.0, sin(angle)) * reach
		"rays":
			# As a star has them: in a few directions, the squares of each in a row.
			var ray := n % int(layer.rays)
			var high := (ray + 0.5) / float(layer.rays) * (1.0 - float(layer.get("above", 0.0))) + float(layer.get("above", 0.0)) * 0.98
			var level := sqrt(maxf(1.0 - pow(high * 2.0 - 1.0, 2.0), 0.0))
			@warning_ignore("integer_division")
			at = Vector3(cos(ray * 2.4) * level, high * 2.0 - 1.0, sin(ray * 2.4) * level) * reach * float(n / int(layer.rays)) / maxf(many / float(layer.rays) - 1.0, 1.0)
		"line":
			# Straight on, from the middle to as far as `long`.
			at = Vector3(dice.randf_range(-1.0, 1.0) * reach, 0.0, float(layer.long) * big * (n + dice.randf()) / many)
		"arc":
			# From one side to the other, over the top, in five lanes.
			angle = PI * n / many
			at = Vector3(0.0, sin(angle), -cos(angle)) * (reach - (n % 5) * PIXEL * 2.0)
		"wall":
			at = Vector3(dice.randf_range(-1.0, 1.0) * reach, 0.0, dice.randf_range(-0.12, 0.12))
	at.y += layer.get("tall", 0.0) * big * dice.randf()
	return at


## Which way it goes from there.
static func _way(layer: Dictionary, from: Vector3, dice: RandomNumberGenerator) -> Vector3:
	var way := Vector3.UP
	match layer.get("way", "up") as String:
		"out":
			way = from.normalized() if from.length() > 0.001 else Vector3.UP
		"aside":
			way = Vector3(from.x, 0.0, from.z).normalized()
		"ahead":
			way = Vector3.BACK
		"down":
			way = Vector3.DOWN
		"any":
			way = Vector3(dice.randfn(), dice.randfn(), dice.randfn()).normalized()
	var cone: float = layer.get("cone", 0.0)
	if cone > 0.0:
		way = (way + Vector3(dice.randfn(), dice.randfn(), dice.randfn()) * cone * 0.6).normalized()
	return way


## Seconds until it is down on the ground, which is as high as the middle of the effect.
static func _lands(high: float, up: float, drag: float, falls: float, within: float) -> float:
	var t := 0.0
	while t < within:
		t += 0.02
		var way := (1.0 - exp(-drag * t)) / drag if drag > 0.01 else t
		if high + up * way - falls * ((t - way) / drag if drag > 0.01 else 0.5 * t * t) < 0.0:
			return t
	return NEVER


static func _pair(value: Variant) -> Vector2:
	return Vector2(value[0], value[1]) if value is Array else Vector2(value, value)
