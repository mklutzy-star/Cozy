class_name Cloud
extends Node3D
## What fire and water make between them once they are out of the ball: a cloud of steam
## that hides things and loosens glue, a small cloud that rains, or a hot spring.

const STEAMS := 8.0
## How far round the middle it rains, and from how high.
const RAINS_OVER := 1.25
const HIGH := 3.0
## Litres in one of its drops, and in all of them together.
const DROP := 0.06
const MOST := 40.0
const WIDEST := 6.0
## Two of the same casting that are closer than this, across and up, become one.
const ACROSS := {steam = 1.2, rain = 1.1, spring = 0.8}
const UP := {steam = 1.5, rain = 6.0, spring = 0.5}

static var all: Array[Cloud] = []

## "steam", "rain" or "spring".
var what := "steam"
## Metres across for steam. Litres a second for the other two.
var much := 1.0
var lasts := STEAMS
var cast: PageCast

var _age := 0.0
var _is_over := false
## How wide it was made. And what makes it bigger.
var _was := 1.0
var _swelling: Tween
var _due := 0.0
var _since := 1.0
## The ground that it rains on.
var _ground := Vector3.ZERO
var _look: MultiMeshInstance3D


func _init(its_kind := "steam", how_much := 1.0) -> void:
	what = its_kind
	much = how_much


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var places: Array[Transform3D] = []
	match what:
		"steam":
			much = clampf(much, 0.5, WIDEST)
			_was = much
			for n in clampi(roundi(8.0 + much * 5.0), 10, 26):
				var out := Vector2.from_angle(n * 2.4) * much * 0.72 * sqrt((n + 0.5) / 18.0)
				places.append(Transform3D(Basis.from_scale(Vector3.ONE * much * randf_range(0.7, 1.05)), Vector3(out.x, much * randf_range(0.05, 0.6), out.y)))
			_show(places, {steam = 1.0, middle = Vector3(0.93, 0.95, 0.97), pixels = 34.0})
		"rain":
			much = minf(much, MOST / lasts)
			_ground = global_position + Vector3.DOWN * HIGH
			var under := Matter.current.ray(global_position, global_position + Vector3.DOWN * HIGH * 2.0, Matter.GROUND)
			if under:
				_ground = under.position
			for n in 7:
				var out := Vector2.from_angle(TAU * n / 6.0) * RAINS_OVER * (0.0 if n == 6 else 0.7)
				places.append(Transform3D(Basis.from_scale(Vector3.ONE * randf_range(1.25, 1.6)), Vector3(out.x, randf_range(-0.12, 0.2), out.y)))
			_show(places, {rain = 1.0, top = Vector3(0.80, 0.85, 0.92), middle = Vector3(0.64, 0.70, 0.80), low = Vector3(0.50, 0.56, 0.67), pixels = 40.0})
		"spring":
			much = minf(2.0 * much, MOST / lasts)
			_ground = global_position
	if _look:
		scale = Vector3.ONE * 0.1
		_swell(1.0)


func _swell(to: float) -> void:
	if _swelling:
		_swelling.kill()
	_swelling = create_tween()
	_swelling.tween_property(self, "scale", Vector3.ONE * to, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Some more of the same goes into it. False if that is too far off.
func takes(there: Vector3, more: float) -> bool:
	var off := there - position
	if _is_over or Vector2(off.x, off.z).length() > ACROSS[what] or absf(off.y) > UP[what]:
		return false
	match what:
		"steam":
			much = minf(pow(pow(much, 3.0) + pow(more, 3.0), 1.0 / 3.0), WIDEST)
			_swell(much / _was)
		"rain":
			# It hangs above the highest ball of a wall.
			much = minf(much + more, MOST / lasts)
			position.y = maxf(position.y, there.y)
		"spring":
			much = minf(much + 2.0 * more, MOST / lasts)
	return true


## The spell that it came from has ended.
func leave() -> void:
	lasts = 0.0


func _show(places: Array[Transform3D], values: Dictionary) -> void:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/look/cloud.gdshader")
	for key: String in values:
		skin.set_shader_parameter(key, values[key])
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = SpellLook.card()
	many.instance_count = places.size()
	for n in places.size():
		many.set_instance_transform(n, places[n])
		many.set_instance_custom_data(n, Color(randf(), float(n) / places.size(), 0, 0))
	_look = MultiMeshInstance3D.new()
	_look.multimesh = many
	_look.material_override = skin
	_look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_look)


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	_since += delta
	if _age > lasts:
		_is_over = true
		set_physics_process(false)
		if _swelling:
			_swelling.kill()
		var fade := create_tween()
		fade.tween_property(self, "scale", Vector3.ONE * 0.05, 1.0 if _look else 0.01).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fade.tween_callback(queue_free)
		return
	match what:
		"steam":
			_steam()
		"rain":
			_rain(delta)
		"spring":
			_well_up(delta)


## It is hot and wet in there. Glue lets go, and frost and ice too.
func _steam() -> void:
	if _since < 0.5:
		return
	_since = 0.0
	Matter.current.warm(global_position, much, 0.6)
	for thing in Matter.current.things:
		if thing.is_inside_tree() and thing.stuck > 0.0 and thing.middle().distance_to(global_position) < much + thing.half_size() * 0.5:
			thing.stuck = minf(thing.stuck, 0.01)


func _rain(delta: float) -> void:
	_due += much * delta
	while _due > DROP:
		_due -= DROP
		var out := Vector2.from_angle(randf() * TAU) * RAINS_OVER * sqrt(randf())
		Matter.current.water.add_drop(global_position + Vector3(out.x, -0.25, out.y), Vector3.DOWN * 2.0, DROP)
	if _since > 0.5 and _age > 0.7:
		_since = 0.0
		Matter.current.doused.emit(_ground, RAINS_OVER)
		Matter.current.warm(_ground, RAINS_OVER, 0.6)


func _well_up(delta: float) -> void:
	_due += much * delta
	while _due > DROP * 0.8:
		_due -= DROP * 0.8
		var out := Vector2.from_angle(randf() * TAU) * randf_range(0.1, 0.7)
		Matter.current.water.add_drop(global_position + Vector3(out.x * 0.15, 0.06, out.y * 0.15), Vector3(out.x, randf_range(2.0, 3.4), out.y), DROP * 0.8)
	if _since > 0.35:
		_since = 0.0
		Matter.current.puff(global_position + Vector3.UP * 0.35, Color("eef3f6"), 0.22)
		Matter.current.warm(global_position, 1.3, 0.5)
