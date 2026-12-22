class_name Echo
extends Node3D
## Somebody or something that was here before, as a spell of light and dark shows it: a pale
## shape that does over and over what was done then.

## How solid one is, and seconds for it to rise out of the ground, and to go.
const PALE := 0.62
const RISES := 1.4
const GOES := 0.7
## Higher than anybody, in metres.
const TALL := 1.95
## Moments of PastSteps that are shown before and after somebody passed.
const BEFORE := 35
const AFTER := 65
## Whoever walks leaves a picture of themselves behind every so many metres, as on one of
## Marey's photographs. Each of them fades in so many seconds.
const APART := 1.05
const PICTURES := 4
const FADES := 2.8
## Seconds between one time and the next.
const RESTS := 0.6
## Seconds for a thing to go from where it was to where it is.
const CARRIES := 4.0

## How much of it there is, from 0 to 1. The spell sets this.
var clear := 0.0

var _age := 0.0
var _gone := 0.0
var _is_leaving := false
## What it does, with the seconds since the last time.
var _does := Callable()
var _skins: Array[ShaderMaterial] = []

## Somebody who walks: their moments, and which one it is now.
var _spots := PackedVector3Array()
var _turns := PackedFloat32Array()
var _speeds := PackedFloat32Array()
var _moment := 0.0
var _walker: DetectiveModel
var _pictures: Array[DetectiveModel] = []
var _taken := PackedFloat32Array()
var _next := 0
var _last := Vector3.INF

## A thing, where it was and where it is now.
var _thing: Thing
var _copy: MeshInstance3D
var _from := Transform3D.IDENTITY


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true


## Somebody passes by again. With `pictures` they leave some of themselves behind.
static func of_walk(steps: PastSteps, moment: int, pictures := true) -> Echo:
	var echo := Echo.new()
	for n in steps.round_about(moment, BEFORE, AFTER):
		echo._spots.append(steps.spots[n])
		echo._turns.append(steps.turns[n])
		echo._speeds.append(steps.speeds[n])
	echo._walker = echo._add_walker()
	if pictures:
		for n in PICTURES:
			echo._pictures.append(echo._add_walker())
			echo._pictures[-1].visible = false
		echo._taken.resize(PICTURES)
	echo._does = echo._walk
	return echo


## Somebody stands still in the middle of what they did at one moment.
static func of_moment(steps: PastSteps, moment: int) -> Echo:
	var echo := Echo.new()
	echo._walker = echo._add_walker()
	echo._spots = steps.spots.slice(moment, moment + 1)
	echo._turns = steps.turns.slice(moment, moment + 1)
	echo._speeds = steps.speeds.slice(moment, moment + 1)
	echo._does = echo._stand
	return echo


## Somebody without a face at a place that `Furnishings.spot` gives. `size` is how tall they
## are, with 1 for a grown-up.
static func of_somebody(place: Dictionary, skirt: bool, size := 1.0) -> Echo:
	var echo := Echo.new()
	var figure := MeshInstance3D.new()
	figure.mesh = SpiritBuilder.build(place.pose, skirt)
	figure.material_override = echo._new_skin()
	figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	echo.add_child(figure)
	var turn := Basis(Vector3.UP, place.facing)
	var at: Vector3 = place.at
	match place.pose:
		"sit":
			at.y += place.high - SpiritBuilder.SEAT * size
		"kneel":
			at.y += place.high
		"lie":
			# On their back, with their head on the pillow.
			at += turn * Vector3.FORWARD * 0.8 * size + Vector3.UP * (place.high + 0.12)
			turn *= Basis(Vector3.RIGHT, PI / 2.0)
	echo.transform = Transform3D(turn.scaled_local(Vector3.ONE * size), at)
	echo._does = echo._be_there.bind(figure, place.pose)
	return echo


## A thing goes from where it was picked up to where it is now, again and again.
static func of_thing(thing: Thing) -> Echo:
	var echo := Echo.new()
	echo._thing = thing
	echo._copy = MeshInstance3D.new()
	echo._copy.mesh = thing.mesh.mesh
	echo._copy.material_override = echo._new_skin()
	echo._copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	echo.add_child(echo._copy)
	echo._copy.add_child(Shapes.trail([Color("ffffff"), Color("d5e4ff"), Color("a9c6f5"), Color("7fa3e0")], 0.13, 0.7))
	echo._from = thing.look.global_transform
	if has_moved(thing):
		echo._from.origin = thing.came_from
	echo._does = echo._go_back
	return echo


## True if somebody has carried it here from somewhere else.
static func has_moved(thing: Thing) -> bool:
	return thing.came_from != Vector3.INF and thing.came_from.distance_to(thing.look.global_position) > 0.3


func leave() -> void:
	_is_leaving = true


func is_going() -> bool:
	return _is_leaving


func _process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	if _is_leaving:
		_gone += delta / GOES
		if _gone >= 1.0:
			queue_free()
			return
	_does.call(delta)


func _new_skin() -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://magic/spirit.gdshader")
	skin.set_shader_parameter("alpha", 0.0)
	_skins.append(skin)
	return skin


func _add_walker() -> DetectiveModel:
	var one: DetectiveModel = load("res://character/detective.scn").instantiate()
	one.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(one)
	one.become(_new_skin())
	return one


## How it looks now: `share` of what it could be, risen out of the ground at `foot`.
func _show(skin: ShaderMaterial, foot: float, share := 1.0, risen := 1.0) -> void:
	skin.set_shader_parameter("foot", foot)
	skin.set_shader_parameter("rise", TALL * risen if risen < 1.0 else 100.0)
	skin.set_shader_parameter("alpha", PALE * share * clear * (1.0 - _gone))


# --- What they do --------------------------------------------------------------------------

func _walk(delta: float) -> void:
	var last := _spots.size() - 1.0
	_moment += delta / PastSteps.EVERY
	if _moment > last + RESTS / PastSteps.EVERY:
		_moment = 0.0
		_last = Vector3.INF
	var at := clampf(_moment, 0.0, last)
	var n := floori(at)
	var next := mini(n + 1, _spots.size() - 1)
	_walker.global_position = _spots[n].lerp(_spots[next], at - n)
	_walker.rotation.y = lerp_angle(_turns[n], _turns[next], at - n)
	_walker.animate(_speeds[n], delta)
	_show(_skins[0], _walker.global_position.y, clampf(minf(at, last - at) / 8.0, 0.0, 1.0))
	for k in _pictures.size():
		_taken[k] = maxf(_taken[k] - delta / FADES, 0.0)
		_pictures[k].visible = _taken[k] > 0.02
		_show(_skins[k + 1], _pictures[k].global_position.y, _taken[k] * 0.7)
	if _pictures and at > 4.0 and at < last - 4.0 and _last.distance_to(_walker.global_position) > APART:
		if _last != Vector3.INF:
			_take_picture()
		_last = _walker.global_position


## One of the copies stays behind as they are now.
func _take_picture() -> void:
	var picture := _pictures[_next]
	picture.global_transform = _walker.global_transform
	var limbs := _walker.find_children("*", "Node3D", true, false)
	var copies := picture.find_children("*", "Node3D", true, false)
	for n in limbs.size():
		(copies[n] as Node3D).transform = (limbs[n] as Node3D).transform
	_taken[_next] = 1.0
	_next = (_next + 1) % _pictures.size()


## In the middle of a step, if they were walking.
func _stand(delta: float) -> void:
	_walker.global_position = _spots[0]
	_walker.rotation.y = _turns[0]
	if _age < 0.6:
		_walker.animate(_speeds[0], delta)
	_show(_skins[0], _spots[0].y, 0.85 + 0.15 * sin(_age * 2.3))


## They breathe, and sway a little over what they do.
func _be_there(_delta: float, figure: MeshInstance3D, pose: String) -> void:
	figure.rotation.x = (0.02 if pose == "lie" else 0.05) * sin(_age * 1.3) - (0.06 if pose == "sit" else 0.0)
	figure.rotation.z = 0.02 * sin(_age * 0.83)
	_show(_skins[0], global_position.y, 1.0, minf(_age / RISES, 1.0) if pose != "lie" else 1.0)


func _go_back(_delta: float) -> void:
	if not is_instance_valid(_thing) or not _thing.is_seen():
		leave()
		return
	var t := fmod(_age / CARRIES, 1.0)
	var on := smoothstep(0.35, 0.85, t)
	_copy.global_transform = _from.interpolate_with(_thing.look.global_transform, on).translated(Vector3.UP * (0.02 + 0.25 * sin(PI * on)))
	_show(_skins[0], -1000.0, smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.92, 1.0, t)))
