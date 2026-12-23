class_name Shot
extends Node3D
## An arrow, a bolt or a bullet in the air. It falls as it flies, sticks in what is soft
## enough, and breaks on what isn't. What it does goes by the tags of what it meets.

const FALLS := 9.8
const LASTS := 6.0
## How long it stays where it has stuck, and how many can.
const STAYS := 40.0
const MOST := 24
## How deep it goes in, in metres.
const DEEP := 0.09

static var _stuck: Array[Node3D] = []

var _going := Vector3.ZERO
var _facts: Dictionary
var _strength := 1.0
var _age := 0.0
var _look: MeshInstance3D


## Looses one from here, so that it lands on the mark.
static func loose(facts: Dictionary, from: Vector3, mark: Vector3, strength: float) -> Shot:
	var shot := Shot.new()
	shot._facts = facts
	shot._strength = strength
	var speed: float = facts.speed * lerpf(0.75, 1.0, clampf(strength, 0.0, 1.0))
	shot._going = _aim(from, mark, speed)
	shot._look = _drawn(facts)
	# Its tip is where the shot is.
	shot._look.position.z = facts.get("tip", 0.0)
	shot.add_child(shot._look)
	shot.position = from
	shot.basis = _along(shot._going)
	shot.top_level = true
	Matter.current.add_child(shot)
	shot.reset_physics_interpolation()
	return shot


## How it has to leave to land there: a little above the mark, because it falls.
static func _aim(from: Vector3, mark: Vector3, speed: float) -> Vector3:
	var to := mark - from
	var away := Vector2(to.x, to.z).length()
	if away < 0.5:
		return to.normalized() * speed
	var v := speed * speed
	var room := v * v - FALLS * (FALLS * away * away + 2.0 * to.y * v)
	var tilt := atan2(v - sqrt(maxf(room, 0.0)), FALLS * away)
	return Vector3(to.x / away * cos(tilt), sin(tilt), to.z / away * cos(tilt)) * speed


## Which way it points, also when it flies straight up or down.
static func _along(way: Vector3) -> Basis:
	return Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.999 else Vector3.BACK)


static func _drawn(facts: Dictionary) -> MeshInstance3D:
	if facts.has("model"):
		var shaft := ItemModels.in_parts(ItemModels.FROM_ARMS + (facts.model as String))
		shaft.material_override = ItemModels.material(Items.ARMS)
		return shaft
	# A bullet is only a streak.
	var streak := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.03, 0.03, 1.3)
	streak.mesh = bar
	streak.material_override = Shapes.flat(Color("fff2bd"))
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return streak


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > LASTS:
		queue_free()
		return
	var from := global_position
	_going.y -= FALLS * delta
	var to := from + _going * delta
	if _meets_small_things(from, to):
		return
	var past: Array[RID] = []
	for tries in 6:
		var hit := Matter.current.ray(from, to, Matter.GROUND | Matter.SMALL | Matter.BIG, past)
		if hit.is_empty():
			break
		if not _meets(hit):
			return
		past.append(hit.rid)
	_splash(from, to)
	global_position = to
	basis = _along(_going)


## What stands on tables has nothing solid to it until something hits it.
func _meets_small_things(from: Vector3, to: Vector3) -> bool:
	var first := Furnishings.first_met(from, to, 0.01)
	if first.is_empty() or Matter.current.ray(from, first.at as Vector3, Matter.GROUND | Matter.BIG):
		return false
	var piece: Furnishings.Piece = first.piece
	_meets({position = first.at, normal = to.direction_to(from), collider = piece.building.let_loose(piece)})
	return true


## It has met something. True if it goes on through it.
func _meets(hit: Dictionary) -> bool:
	var at: Vector3 = hit.position
	var tags := Matter.current.tags_on(hit)
	var way := _going.normalized()
	if tags.has("glass"):
		for leaf in DoorsAndWindows.panes_near(at, 0.0):
			leaf.building.break_pane(leaf, at + way)
			return true
	Furnishings.come_loose(at, 0.2, 0.5)
	Matter.current.add_child(Flecks.burst("strikes", at, 0.55))
	var thing := hit.collider as Thing
	if thing:
		thing.knock(at, way, _facts.push as float * _strength)
	else:
		Matter.current.chip(tags, at, 0.6, hit.normal as Vector3)
	if _facts.has("model") and Tags.most(tags, "hard") == 0.0 and not (thing and thing.is_queued_for_deletion()):
		_stick_in(hit.collider as Node3D, at + way * DEEP)
	elif _facts.has("model"):
		Matter.current.add_child(Flecks.burst("snaps", at, 1.0, hit.normal as Vector3))
	queue_free()
	return false


## It stays there for a while, and goes where that goes.
func _stick_in(host: Node3D, tip: Vector3) -> void:
	remove_child(_look)
	(((host as Thing).look if host is Thing else host) as Node3D).add_child(_look)
	_look.global_transform = Transform3D(basis, tip + basis * Vector3(0, 0, _facts.tip as float))
	_look.reset_physics_interpolation()
	_stuck = _stuck.filter(func(one: Variant) -> bool: return is_instance_valid(one))
	_stuck.append(_look)
	if _stuck.size() > MOST:
		(_stuck.pop_front() as Node3D).queue_free()
	var fades := _look.create_tween()
	fades.tween_interval(STAYS)
	fades.tween_callback(_look.queue_free)


## Where it goes into the sea or the tarn.
func _splash(from: Vector3, to: Vector3) -> void:
	var top := Matter.current.water_top(to)
	if from.y > top and to.y <= top:
		Matter.current.add_child(Flecks.burst("splash", from.lerp(to, (from.y - top) / (from.y - to.y)), 0.5))
