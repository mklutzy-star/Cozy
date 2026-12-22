class_name Wisp
extends Node3D
## A little fire that is alive. It keeps the detective company, goes to look at
## whatever they stop to look at, and lights any wick it comes near.

const STAYS := 100.0
const TALL := 0.27
const TOP_SPEED := 9.0
## How far from the detective it will go to look at something.
const CURIOUS := 9.0
## It lights a candle this close to it without being asked.
const HELPFUL := 1.6
## Seconds of standing still before it goes to look.
const PATIENCE := 0.7

static var all: Array[Wisp] = []

var player: Player
var spell: LastingSpell
## Which of several it is, so that they keep apart.
var place := 0
## A stronger spell hatches a larger one.
var size := 1.0

var _flame := Flame.new()
var _light := OmniLight3D.new()
var _trail := Shapes.trail([Color("ffe08a"), Color("ffb03a"), Color("f0661e"), Color("a8301a")], 0.1, 0.28)
var _speed := Vector3.UP * 3.4
var _time := 0.0
var _still := 0.0
var _since_look := 0.0
var _next_blink := 1.0
var _gaze := Vector2.ZERO
## What it has been sent to light: {thing} or {at, normal, stuff}.
var _errand := {}
var _seen := Vector3.INF
var _out := false


func _ready() -> void:
	all.append(self)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_flame.tall = TALL * size
	_flame.shines = false
	_flame.position.y = -TALL * size * 0.45
	add_child(_flame)
	_flame.skins[0].set_shader_parameter("eyes", true)
	_flame.flare(0.5)
	_light.light_color = Flame.LIGHT
	_light.omni_range = 8.0 * size
	_light.light_energy = 1.2
	add_child(_light)
	add_child(_trail)
	reset_physics_interpolation()
	Matter.current.doused.connect(_on_doused)
	Matter.current.blown.connect(_on_blown)
	spell.join(self)
	spell.ended.connect(go_out)


func _exit_tree() -> void:
	all.erase(self)


## Goes to light this, then comes back.
func send(target: Dictionary) -> void:
	_errand = target


func go_out() -> void:
	if _out:
		return
	_out = true
	all.erase(self)
	if is_instance_valid(spell):
		spell.part(self)
	_trail.emitting = false
	_flame.die_down(0.25)
	Matter.current.puff(global_position, Color("6b6663"), 0.2)
	create_tween().tween_property(_light, "light_energy", 0.0, 0.3)
	await get_tree().create_timer(0.5).timeout
	queue_free()


func _physics_process(delta: float) -> void:
	if Matter.current.paused or _out:
		return
	_time += delta
	var walking := Vector2(player.velocity.x, player.velocity.z).length() > 0.3
	_still = 0.0 if walking else _still + delta
	_since_look += delta
	if _since_look > 0.15:
		_since_look = 0.0
		_look_round()
	var goal := _goal()
	var way := goal - global_position
	# A soft spring: it darts off, then overshoots a little.
	_speed += (way * 16.0 - _speed * 5.0) * delta
	_speed = _speed.limit_length(TOP_SPEED)
	global_position += _speed * delta
	if _errand and way.length() < 0.25:
		_do_errand()
	var dry := player.bubble != null and global_position.distance_to(player.bubble.global_position) < Bubble.WIDE
	if not dry and Matter.current.water_top(global_position) > global_position.y:
		_on_doused(global_position, 1.0)
	_warm_by_fire(delta)
	_pose(delta)


## Where it wants to be.
func _goal() -> Vector3:
	var bob := Vector3(sin(_time * 1.7 + place) * 0.1, sin(_time * 2.9 + place * 2.0) * 0.09, cos(_time * 1.3 + place) * 0.1)
	if _errand:
		var thing: Thing = _errand.get("thing")
		if _errand.has("thing") and (not is_instance_valid(thing) or not thing.is_inside_tree()):
			_errand = {}
		else:
			return thing.flame_point() + Vector3.UP * 0.12 if thing else _errand.at + _errand.normal * 0.2
	if _still > PATIENCE and _seen != Vector3.INF:
		var turn := _time * 0.9 + TAU * place / 3.0
		return _seen + Vector3(cos(turn) * 0.45, 0.35, sin(turn) * 0.45) + bob
	var beside := player.model.global_basis * Vector3(-0.62 - 0.1 * place, 1.55 + 0.22 * place, 0.12 - 0.35 * place)
	return _clear(player.global_position + beside) + bob


## The same spot, or as near to it as there is room for.
func _clear(spot: Vector3) -> Vector3:
	var chest := player.global_position + Vector3.UP * 1.3
	var wall := Matter.current.ray(chest, spot, Matter.GROUND)
	return wall.position + (chest - wall.position).normalized() * 0.2 if wall else spot


## Notices what the crosshair is on, and any candle that wants lighting.
func _look_round() -> void:
	_seen = Vector3.INF
	if player.aiming or player.busy:
		return
	var aim := Aim.from(player)
	if aim.hit and aim.away(aim.point) > 2.0 and aim.away(aim.point) < CURIOUS:
		_seen = aim.point + aim.hit.normal * 0.35
	if _errand:
		return
	for thing in Matter.current.things:
		if thing.is_inside_tree() and thing.facts.has("wick") and not thing.lit and thing.damp <= 0.0 and thing.flame_point().distance_to(global_position) < HELPFUL:
			_errand = {thing = thing}
			return


func _do_errand() -> void:
	var words: Dictionary = SpellBook.SPELLS.fire
	get_parent().add_child(Shapes.sparks(global_position, words.pale, 14, 2.2, 0.6, 0.028, 0.5))
	if _errand.has("thing"):
		Matter.current.heat(_errand.thing, spell.manner)
	else:
		Matter.current.heat_spot(_errand.at, _errand.normal, _errand.stuff, spell.manner)
	_errand = {}
	_speed = Vector3.UP * 4.0


## A fire nearby gives it back some of its time.
func _warm_by_fire(delta: float) -> void:
	for blaze in Matter.current.blazes:
		if blaze.is_burning() and blaze.global_position.distance_to(global_position) < 1.6:
			spell.renew(delta * 7.0)
			return


func _on_doused(at: Vector3, reach: float) -> void:
	if not _out and global_position.distance_to(at) < reach + 0.3:
		Matter.current.puff(global_position, Color("eef3f6"), 0.3)
		go_out()


## Wind throws it about.
func _on_blown(centre: Vector3, reach: float, wind: Vector3) -> void:
	if global_position.distance_to(centre) < reach:
		_speed += wind * 0.05


func _pose(delta: float) -> void:
	var skin := _flame.skins[0]
	var view := player.camera().global_basis
	var fast := _speed.length() / TOP_SPEED
	# It stretches the way it goes, and leans back from it.
	_flame.scale = _flame.scale.lerp(Vector3(1.0 - 0.2 * fast, 1.0 + 0.35 * fast + 0.05 * sin(_time * 7.0), 1.0), delta * 10.0)
	skin.set_shader_parameter("lean", clampf(-_speed.dot(view.x) * 0.16, -0.7, 0.7))
	var look := Vector2(_speed.dot(view.x), _speed.dot(view.y)) * 0.6
	if _still > PATIENCE and _seen != Vector3.INF and fast < 0.25:
		var to := (_seen - global_position).normalized()
		look = Vector2(to.dot(view.x), to.dot(view.y))
	_gaze = _gaze.lerp(look.limit_length(1.0), delta * 9.0)
	skin.set_shader_parameter("gaze", _gaze)
	_next_blink -= delta
	if _next_blink < 0.0:
		_next_blink = randf_range(1.6, 4.5) if randf() > 0.2 else 0.25
	skin.set_shader_parameter("open", 0.0 if _next_blink < 0.12 else 1.0)
	# It burns low towards the end.
	var strength := clampf(spell.left() / 12.0, 0.25, 1.0) if is_instance_valid(spell) else 0.25
	_light.light_energy = (1.2 + 0.14 * sin(_time * 8.0) + 0.1 * sin(_time * 21.0)) * strength
