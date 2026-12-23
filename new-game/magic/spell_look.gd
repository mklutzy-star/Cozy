class_name SpellLook
extends Node3D
## How a spell looks. By itself it is a ball of whatever is in it: with earth a small
## world, with a sea, plants, weather, day and night. Where several stand together each is
## a piece of a wall (LookBlock), and with Bolt it is an arrow (LookArrow). It only shows.
## Whoever makes it moves it, and what it does is not here.
##
## Everything is a few parts one unit across that all spells share, so that a whole wall of
## them costs little. Nothing in it is see-through, and it has no light of its own: `glow`
## says how much light it ought to give.

enum Form { BALL, BLOCK, ARROW }

const FLAMES := {
	"plain": [Color(1.0, 0.80, 0.36), Color(1.0, 0.55, 0.18), Color(0.89, 0.29, 0.12)],
	"flare": [Color(1.0, 0.98, 0.86), Color(1.0, 0.88, 0.48), Color(1.0, 0.68, 0.26)],
	"black": [Color(0.17, 0.09, 0.34), Color(0.42, 0.21, 0.74), Color(1.0, 0.49, 0.21)],
}
const SHADES: Array[Color] = [Color(0.09, 0.05, 0.20), Color(0.21, 0.11, 0.43), Color(0.62, 0.44, 1.0)]
## From the brightest to the darkest, for tails, bursts and rings.
const TONES := {
	"fire": [Color(1.0, 0.94, 0.72), Color(1.0, 0.72, 0.28), Color(0.93, 0.36, 0.12), Color(0.55, 0.15, 0.08)],
	"earth": [Color(0.80, 0.74, 0.64), Color(0.62, 0.57, 0.51), Color(0.47, 0.41, 0.37), Color(0.31, 0.26, 0.24)],
	"water": [Color(0.94, 0.98, 1.0), Color(0.66, 0.88, 0.97), Color(0.42, 0.70, 0.89), Color(0.25, 0.49, 0.75)],
	"nature": [Color(0.86, 0.95, 0.56), Color(0.62, 0.80, 0.36), Color(0.42, 0.63, 0.27), Color(0.26, 0.42, 0.19)],
	"wind": [Color(1.0, 1.0, 0.98), Color(0.94, 0.95, 0.91), Color(0.82, 0.86, 0.85), Color(0.65, 0.71, 0.73)],
	"light": [Color(1.0, 1.0, 1.0), Color(1.0, 0.97, 0.80), Color(1.0, 0.89, 0.52), Color(0.98, 0.74, 0.32)],
	"dark": [Color(0.62, 0.44, 1.0), Color(0.30, 0.17, 0.58), Color(0.13, 0.07, 0.28), Color(0.05, 0.03, 0.12)],
	"space": [Color(0.94, 1.0, 1.0), Color(0.48, 0.95, 0.93), Color(0.40, 0.62, 0.95), Color(0.52, 0.38, 0.95)],
}
const LEAVES: Array[int] = [Growth.TRAIL, Growth.BEAN_LEAF, Growth.FERN]
const FLOWERS: Array[int] = [Growth.DAISY, Growth.THRIFT, Growth.BLUEBELL, Growth.BEAN_FLOWER]
const NIGHT_FLOWERS: Array[int] = [Growth.BLUEBELL, Growth.MUSHROOM, Growth.LILY, Growth.SNOWDROP]
## What stands on a ball is in this many different places, so that a wall has some variety.
const KINDS := 3
## A piece of a wall inside a force field leaves this much room for the skin round it, and
## one that has a skin to itself is this small.
const IN_SLAB := 0.97
const IN_SKIN := 0.55
## What is inside a field has to fit in it. In one that is big enough to walk into it hangs
## near the top like a lamp, this far from its middle, and is no bigger than this.
const IN_FIELD := 0.78
const HANGS := 0.62
const LAMP := 0.3
## How long the line behind it stays in the air, in seconds.
const TAIL := 0.28

static var _all := {}

var ball: Ball:
	set(value):
		ball = value
		if _tail:
			_tail.queue_free()
			_tail = null
		if is_node_ready():
			_build()
var radius := Ball.RADIUS:
	set(value):
		radius = maxf(value, 0.001)
		_parts.scale = Vector3.ONE * radius
		_fit()
		if _heart:
			# The star in the middle of an empty field stays small, so that it is in nobody's way.
			_heart.scale = Vector3.ONE * minf(1.0, 0.3 / radius)
			_heart.visible = radius < 0.8
		if _tail:
			_tail.width = radius * (0.8 if arrow else 1.7)
## How fast it is moving, in metres a second. It has a tail while it moves, and an arrow
## points the way it goes.
var going := Vector3.ZERO:
	set(value):
		going = value
		_set_tail()
		if going.length() > 0.5:
			point(going)
## It flies like an arrow, with a long thin tail.
var arrow := false
var form := Form.BALL
## For a piece of a wall: how much room it has there and where in the wall it is, both in
## radii, and whether it has nothing above it, stands on the ground, and is the last one
## at the left or the right. Along those edges a wall is uneven, like anything that grew
## or was thrown up in a moment.
var room := Vector3.ONE * 1.9
var place := Vector3.ZERO
var is_top := true
var is_foot := true
var is_left := true
var is_right := true
## How many times Strength is on it, up to 3. Each is a bright ring close round it.
var strong := 0:
	set(value):
		strong = value
		if is_node_ready():
			_build()
## A field that somebody else draws has none here.
var has_skin := true:
	set(value):
		has_skin = value
		if is_node_ready():
			_build()
## How much light it ought to give, from 0 for none to about 1.7, and of what colour.
var glow := 0.0
var glow_color := Color(1.0, 0.70, 0.38)

var _parts := Node3D.new()
## What is in it, without the field round that.
var _inner := Node3D.new()
## The parts that turn with the ball. The others face the camera or stay upright.
var _turning := Node3D.new()
var _tail: Trail3D
var _heart: MeshInstance3D
var _leaving := false


func _init(what: Ball, its_radius := Ball.RADIUS) -> void:
	ball = what
	radius = its_radius
	_inner.add_child(_turning)
	_parts.add_child(_inner)
	add_child(_parts)


func _ready() -> void:
	_turning.basis = Basis.from_euler(Vector3(0.32, randf() * TAU, 0.0))
	_build()


func _process(delta: float) -> void:
	# Stone lies still once it has landed.
	if form == Form.BALL and (going != Vector3.ZERO or not ball.is_solid()):
		_turning.rotate_object_local(Vector3.UP, delta * 0.55)


## From now on it is one piece of a wall.
func stand_as(its_room: Vector3, its_place: Vector3, top := true, foot := true, left := true, right := true) -> void:
	form = Form.BLOCK
	room = its_room
	place = its_place
	is_top = top
	is_foot = foot
	is_left = left
	is_right = right
	_rebuild()


func fly_as_arrow() -> void:
	form = Form.ARROW
	arrow = true
	_rebuild()


## An arrow points this way from now on.
func point(way: Vector3) -> void:
	if form == Form.ARROW and is_inside_tree() and way.length() > 0.001:
		_parts.basis = pointing((global_basis.orthonormalized().inverse() * way).normalized()).scaled(Vector3.ONE * radius)


func be_a_ball() -> void:
	if form != Form.BALL:
		form = Form.BALL
		_parts.basis = Basis.from_scale(Vector3.ONE * radius)
		_rebuild()


func _rebuild() -> void:
	if is_node_ready():
		_build()


## What is in it hangs on this, without the field round that.
func inner() -> Node3D:
	return _inner


## Which of the few kinds of piece this one is, from where it is in its wall.
func kind() -> int:
	return posmod(roundi(place.x / room.x) * 2 + roundi(place.y / room.y) + roundi(place.z / room.z), KINDS)


## Which ends of its wall a piece is at: `LookMeshes.LEFT`, `RIGHT`, both or neither.
func ends() -> int:
	return (LookMeshes.LEFT if is_left else 0) | (LookMeshes.RIGHT if is_right else 0)


## The same for a shader: 1 for the left end, the right end, the ground and the top.
func edges() -> Vector4:
	return Vector4(float(is_left), float(is_right), float(is_foot), float(is_top))


## It goes out in this many seconds and frees itself, even if its parent is freed first.
func leave(seconds := 0.35) -> void:
	if _leaving:
		return
	_leaving = true
	going = Vector3.ZERO
	if not is_inside_tree():
		queue_free()
		return
	if get_parent() != get_tree().current_scene:
		reparent(get_tree().current_scene if get_tree().current_scene else get_tree().root)
		reset_physics_interpolation()
	var fade := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	fade.tween_property(self, "radius", 0.001, seconds)
	fade.tween_callback(queue_free)


## The colours of everything in it, the brightest of each first.
static func tones(what: Ball) -> Array[Color]:
	var found: Array[Color] = []
	var those: Array = Ball.ELEMENTS.filter(what.has)
	for n in 4:
		@warning_ignore("integer_division")
		found.append(TONES[those[n * those.size() / 4 if those.size() > 1 else 0]][n])
	return found


## The beam of a ball with Laser on it. Set its `length`, up to `most`.
static func beam(what: Ball, wide := 0.2, most := SpellBeam.MOST) -> SpellBeam:
	return SpellBeam.new(what, wide, most)


## What is seen where a ball breaks on something. It frees itself.
static func burst(what: Ball, its_radius: float, at: Vector3, normal: Vector3) -> Node3D:
	var all := Node3D.new()
	all.position = at + normal * 0.03
	all.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var tones_of := tones(what)
	var star := _splash(what, tones_of, false)
	star.scale = Vector3.ONE * clampf(its_radius * 5.2, 0.5, 9.0)
	star.position = normal * its_radius * 0.5
	all.add_child(star)
	var flat_ring := _splash(what, tones_of, true)
	flat_ring.basis = Basis(Quaternion(Vector3.BACK, normal) if normal.z > -0.999 else Quaternion(Vector3.RIGHT, PI)).scaled_local(Vector3.ONE * clampf(its_radius * 8.0, 0.8, 14.0))
	all.add_child(flat_ring)
	var size := clampf(its_radius, 0.12, 1.2)
	for element in Ball.ELEMENTS.filter(what.has):
		var colors: Array = TONES[element]
		match element:
			"fire": all.add_child(Shapes.sparks(Vector3.ZERO, colors[1], 14, 3.4, 0.6, size * 0.2, 3.0))
			"earth": all.add_child(Shapes.clods(Vector3.ZERO, colors[1], 10, size * 0.6, 3.0))
			"water": all.add_child(Shapes.sparks(Vector3.ZERO, colors[1], 18, 3.6, 0.7, size * 0.26, 9.0))
			"nature": all.add_child(Shapes.burst(Vector3.ZERO, colors[1], 14, size * 0.8, 1.6, 1.1, 1.4, 1.5))
			"wind": all.add_child(Shapes.dust_ring(Vector3.ZERO, colors[1], size * 2.4, 12))
			"light": all.add_child(Shapes.sparks(Vector3.ZERO, colors[1], 14, 2.4, 0.9, size * 0.16, -0.6))
			"dark": all.add_child(Shapes.smoke(Vector3.ZERO, colors[2], 9, size * 1.6, 0.6, 1.1))
			"space": all.add_child(Shapes.sparks(Vector3.ZERO, colors[1], 12, 4.2, 0.45, size * 0.18, 0.0))
	all.ready.connect(func() -> void: all.create_tween().tween_callback(all.queue_free).set_delay(1.6))
	return all


## The star that a mix breaks in, or the ring that it leaves flat on what it hit. It plays
## once and then hides.
static func splash(what: Ball, flat_on: bool) -> MeshInstance3D:
	return _splash(what, tones(what), flat_on)


static func _splash(what: Ball, colors: Array[Color], flat_on: bool) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = card()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.material_override = shared("splash %s %s" % [flat_on, what.key()], func() -> ShaderMaterial:
		var made := ShaderMaterial.new()
		made.shader = load("res://magic/look/splash.gdshader")
		made.set_shader_parameter("tones", as_tones(colors))
		made.set_shader_parameter("flat_on", 1.0 if flat_on else 0.0)
		return made)
	part.set_instance_shader_parameter("own", randf() * 9.0)
	part.set_instance_shader_parameter("age", 0.0)
	part.ready.connect(func() -> void:
		var play := part.create_tween()
		play.tween_method(func(age: float) -> void: part.set_instance_shader_parameter("age", age), 0.0, 1.0, 0.55 if flat_on else 0.38)
		play.tween_callback(part.hide))
	return part


## What the ring of Area is made of, for SpellWave.
static func skin_of_ring(what: Ball) -> ShaderMaterial:
	return shared("wave %s" % what.key(), func() -> ShaderMaterial:
		var made := ShaderMaterial.new()
		made.shader = load("res://magic/look/wave.gdshader")
		var those := Ball.ELEMENTS.filter(what.has)
		var all_tones: Array = []
		for element: String in those:
			all_tones.append_array(TONES[element])
		all_tones.resize(32)
		made.set_shader_parameter("tones", as_tones(all_tones.map(func(color: Variant) -> Color: return color if color else Color.BLACK)))
		made.set_shader_parameter("many", those.size())
		return made)


# --- What it is made of ------------------------------------------------------------------

func _build() -> void:
	for part in _parts.get_children() + _inner.get_children() + _turning.get_children():
		if part != _turning and part != _inner:
			part.queue_free()
	glow = 0.0
	_heart = null
	_fit()
	var bare := ball.kinds() - int(ball.has("space")) <= 0
	if bare:
		pass
	elif form == Form.BLOCK:
		LookBlock.build(self)
	elif form == Form.ARROW:
		LookArrow.build(self)
	else:
		_build_ball()
	if not bare or ball.can("lens"):
		_set_glow()
	if strong > 0 and (form != Form.BLOCK or is_top):
		show_part(card(), shared("strong %d" % strong, func() -> ShaderMaterial:
			var made := ShaderMaterial.new()
			made.shader = load("res://magic/look/strong.gdshader")
			made.set_shader_parameter("rings", float(strong))
			return made), _parts).scale = Vector3.ONE * 3.0
	if ball.has("space"):
		if bare:
			_heart = show_part(_star_mesh(), shared("star white", func() -> Material: return Shapes.flat(Color(0.94, 1.0, 1.0))), _parts)
			radius = radius
		if has_skin:
			var around := show_part(FieldSkin.ball_mesh(), skin("field", func() -> Dictionary: return {}), _parts)
			if form == Form.ARROW and not bare:
				around.scale = LookArrow.SKIN
		if ball.apart:
			show_part(_gate_mesh(), skin("door", func() -> Dictionary: return {}), _parts).rotation = Vector3(-1.05, 0, -0.34)


## As a ball.
func _build_ball() -> void:
	if ball.can("lens"):
		show_part(ball_mesh(), skin("lens", func() -> Dictionary: return {}), _parts if not ball.has("space") else _inner)
		crown()
	else:
		show_part(ball_mesh(), skin_of_ball(), _turning)
		crown()
	if ball.has("nature"):
		_plants()
	if ball.has("wind"):
		_winds()
	if ball.has("water") and ball.has("fire") and not ball.has("wind"):
		show_many(crowd("steam", _steam_places), skin("cloud", func() -> Dictionary: return {"steam": 1.0, "middle": Vector3(0.93, 0.95, 0.97)}), _inner)


## How much light it ought to give.
func _set_glow() -> void:
	if ball.has("light") and not ball.has("dark"):
		glow = 1.7
		glow_color = Color(1.0, 0.92, 0.72)
	elif ball.has("fire") and not ball.has("dark"):
		glow = 0.5 if ball.has("water") else 1.0
		glow_color = Color(1.0, 0.70, 0.38)


## How big what is in it is inside the field. A rock that they ride on fills all of it.
func _fit() -> void:
	var is_big := ball != null and ball.can("field") and not ball.can("floating_rock") and radius >= SpellField.ROOM
	var in_field := IN_FIELD if form != Form.BLOCK else (IN_SKIN if has_skin else IN_SLAB)
	_inner.scale = Vector3.ONE * (LAMP / radius if is_big else in_field if ball and ball.has("space") else 1.0)
	_inner.position = Vector3.UP * (HANGS if is_big else 0.0)
	# A lamp that is only air or water has nothing to show in the middle of it.
	_inner.visible = not (is_big and (ball.can("held_water") or ball.kinds() == 2 and ball.has("wind")))


func skin_of_ball() -> ShaderMaterial:
	return skin("ball", func() -> Dictionary:
		var values := {}
		for element in Ball.ELEMENTS:
			values["bright" if element == "light" else element] = float(ball.much(element)) / ball.count()
		values.erase("space")
		return values)


func skin_of_flames() -> ShaderMaterial:
	return skin("flames", func() -> Dictionary:
		var hue: Array = FLAMES["black" if ball.can("black_fire") else ("flare" if ball.has("light") else "plain")]
		return {"tones": as_tones([hue[0].lerp(Color.WHITE, 0.5) if not ball.can("black_fire") else hue[0]] + hue), "pixels": Vector2(9, 13)})


func skin_of_plants() -> ShaderMaterial:
	return skin("leaves", func() -> Dictionary: return {
		"plants": load("res://magic/plants.png"),
		"glow": 0.95 if ball.can("night_flowers") else (0.3 if ball.has("light") else 0.0),
		"embers": 1.0 if ball.has("fire") and not ball.has("earth") and not ball.has("water") else 0.0,
		"frost": 0.55 if ball.can("chill") else 0.0})


## What burns and shines round it.
func crown() -> void:
	if not (ball.has("fire") or ball.has("light") or ball.has("dark")):
		return
	var world := ball.has("earth")
	var plain := not world and not ball.has("water") and not ball.has("nature")
	var edge := 0.92 if world else (0.86 if ball.has("water") else (0.76 if ball.has("nature") else 0.67))
	var hot := ball.has("fire") and not ball.has("water") and not (world and ball.has("nature"))
	show_part(card(), skin("crown", func() -> Dictionary:
		var values := {"edge": edge}
		if hot:
			values["flames"] = 0.36 if world else (0.62 if ball.has("nature") else 1.25)
			values["tones"] = as_tones(FLAMES["black" if ball.can("black_fire") else ("flare" if ball.has("light") else "plain")])
		if ball.has("dark") and not ball.can("black_fire") and not (plain and ball.has("light")):
			values["shadows"] = 1.15 if ball.kinds() - int(ball.has("space")) == 1 else 0.6
			values["one_side"] = 0.0 if ball.kinds() - int(ball.has("space")) == 1 else 1.0
			values["shades"] = as_tones(SHADES)
		if ball.has("light"):
			values["rays"] = 1.0
			values["sun"] = 0.0 if plain and not ball.has("fire") and not ball.has("wind") else 1.0
			values["halo"] = tone(Color(1.0, 0.90, 0.60))
			values["glow"] = 1.0
			if ball.can("lens"):
				values["glow"] = 0.0
				values["hole"] = edge * 1.12
		elif ball.has("fire") and not ball.can("black_fire"):
			values["halo"] = tone(Color(1.0, 0.58, 0.26))
			values["glow"] = 0.8 if plain else 0.45
		elif ball.has("dark"):
			values["halo"] = tone(Color(0.52, 0.34, 0.92))
			values["glow"] = 0.8 if ball.kinds() == 1 else 0.5
		return values), _inner).scale = Vector3.ONE * 4.0
	if ball.has("fire") and world and (ball.has("water") or ball.has("nature")):
		# The flames of the volcano.
		show_many(crowd("volcano", _volcano_places), skin_of_flames(), _turning)


func _plants() -> void:
	var world := ball.has("earth")
	var night := ball.can("night_flowers")
	var on := "world" if world else ("drop" if ball.has("water") else "bush")
	show_many(crowd("%s %s" % [on, night], _plant_places.bind(on, night)), skin_of_plants(), _turning)
	if world:
		show_many(crowd("trees", _tree_places), skin("tree", func() -> Dictionary: return {"leaves": as_tones([Color(0.44, 0.65, 0.27), Color(0.60, 0.78, 0.35), Color(0.32, 0.52, 0.24)]), "snow": 1.0 if ball.can("chill") else 0.0}), _turning)


func _winds() -> void:
	var alone := ball.kinds() - int(ball.has("space")) == 1
	show_part(ribbon_mesh(alone), skin("gust", func() -> Dictionary:
		var pale := [Color(1.0, 1.0, 0.98), Color(0.88, 0.91, 0.89), Color(0.68, 0.74, 0.76)]
		if ball.can("dust"):
			pale = [Color(0.98, 0.90, 0.70), Color(0.88, 0.76, 0.52), Color(0.70, 0.56, 0.38)]
		elif ball.has("fire") and not ball.has("water"):
			pale = [Color(1.0, 0.93, 0.74), Color(1.0, 0.76, 0.40), Color(0.94, 0.48, 0.18)]
		return {"pale": tone(pale[0]), "tone": tone(pale[1]), "dark": tone(pale[2]), "cells": Vector2(4, 3), "torn": 0.12, "speed": 0.8, "pixels": Vector2(90, 9)}), _inner)
	if ball.has("water"):
		show_many(crowd("clouds", _cloud_places), skin("cloud", func() -> Dictionary: return {"rain": 1.0, "top": Vector3(0.80, 0.85, 0.92), "middle": Vector3(0.64, 0.70, 0.80), "low": Vector3(0.50, 0.56, 0.67)} if ball.has("fire") else {"snow": 1.0}), _turning)


## It is somewhere else all at once, so its tail doesn't reach from there to here.
func cut_tail() -> void:
	if _tail:
		_tail.queue_free()
		_tail = null
	_set_tail()


## The line it leaves in the air. When it stops, what is behind it wears away by itself.
func _set_tail() -> void:
	var moves := going.length() > 0.5
	if _tail == null:
		if not moves or not is_inside_tree():
			return
		_tail = Shapes.trail(tones(ball), radius * (0.8 if arrow else 1.7), TAIL)
		add_child(_tail)
	_tail.lifetime = (TAIL * 0.7 if arrow else TAIL) if moves else TAIL * 0.4


# --- Where things are on it --------------------------------------------------------------

func _plant_places(dice: RandomNumberGenerator, on: String, night: bool) -> Array:
	var places: Array = []
	var flowers := NIGHT_FLOWERS if night else FLOWERS
	var many: int = {"world": 22, "drop": 20, "bush": 48}[on]
	for way in _round(many, dice.randf() * TAU):
		var flower := dice.randf() < (0.4 if on == "bush" else 0.6)
		var cell: int = flowers[dice.randi() % flowers.size()] if flower else (Growth.GRASS if on == "world" else LEAVES[dice.randi() % LEAVES.size()])
		var tall: float = {"world": 0.3, "drop": 0.36, "bush": 0.54}[on] * dice.randf_range(0.8, 1.25)
		var wide := tall * (0.5 if cell < Growth.TALL_CELLS else 1.0)
		var from: float = {"world": 0.86, "drop": 0.8, "bush": 0.52}[on]
		places.append([Transform3D((pointing(way) * Basis(Vector3.UP, dice.randf() * TAU)).scaled_local(Vector3(wide, tall, wide)), way * from), cell])
	return places


func _tree_places(dice: RandomNumberGenerator) -> Array:
	var places: Array = []
	for way in _round(13, dice.randf() * TAU):
		var tall := dice.randf_range(0.26, 0.42)
		places.append([Transform3D((pointing(way) * Basis(Vector3.UP, dice.randf() * TAU)).scaled_local(Vector3.ONE * tall), way * 0.86), 0])
	return places


func _cloud_places(dice: RandomNumberGenerator) -> Array:
	var places: Array = []
	for n in 5:
		var a := TAU * (n + dice.randf_range(-0.2, 0.2)) / 5.0
		places.append([Transform3D(Basis.from_scale(Vector3.ONE * dice.randf_range(0.62, 0.85)), Vector3(cos(a), dice.randf_range(0.1, 0.62), sin(a)).normalized() * 1.12), 0])
	return places


func _steam_places(dice: RandomNumberGenerator) -> Array:
	var places: Array = []
	for n in 9:
		var a := TAU * n / 9.0
		places.append([Transform3D(Basis.from_scale(Vector3.ONE * dice.randf_range(0.6, 0.95)), Vector3(cos(a) * 0.62, dice.randf_range(0.2, 0.75), sin(a) * 0.62)), 0])
	return places


func _volcano_places(_dice: RandomNumberGenerator) -> Array:
	var way := Vector3(0.35, 0.8, 0.5).normalized()
	var places: Array = []
	for n in 3:
		var tall: float = [0.55, 0.38, 0.34][n]
		places.append([Transform3D(pointing((way + Vector3.UP * 0.8).normalized()).scaled_local(Vector3(tall * 0.62, tall, tall * 0.62)), way * 0.98 + Vector3([0.0, 0.08, -0.07][n], 0, [0.0, -0.05, 0.05][n])), 0])
	return places


## Spread evenly over a ball, one way for each.
static func _round(many: int, start := 0.0) -> Array[Vector3]:
	var ways: Array[Vector3] = []
	for n in many:
		var y := 1.0 - 2.0 * (n + 0.5) / many
		var out := sqrt(1.0 - y * y)
		ways.append(Vector3(cos(start + n * 2.39996) * out, y, sin(start + n * 2.39996) * out))
	return ways


## Turned so that y points this way.
static func pointing(way: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, way)) if way.y > -0.999 else Basis(Vector3.RIGHT, PI)


# --- Parts that all balls share ------------------------------------------------------------

static func tone(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)


static func as_tones(colors: Array) -> PackedVector3Array:
	return PackedVector3Array(colors.map(tone))


## Made once, and then the same one for everybody.
static func shared(what: String, make: Callable) -> Variant:
	if not _all.has(what):
		_all[what] = make.call()
	return _all[what]


## One material for all spells of the same mix. `use` tells apart two that are made from
## the same shader.
func skin(file: String, values: Callable, use := "") -> ShaderMaterial:
	return shared("skin %s %s %s" % [file, use, ball.key()], func() -> ShaderMaterial:
		var made := ShaderMaterial.new()
		made.shader = load("res://magic/look/%s.gdshader" % file)
		var all: Dictionary = values.call()
		for key: String in all:
			made.set_shader_parameter(key, all[key])
		return made)


## Many of one mesh, in one of a few sets of places. INSTANCE_CUSTOM is a number of its own
## for each, its turn, and which plant it is.
func crowd(what: String, places: Callable) -> MultiMesh:
	var which := randi() % KINDS
	return shared("crowd %s %d" % [what, which], func() -> MultiMesh:
		var dice := RandomNumberGenerator.new()
		dice.seed = hash(what) + which
		var all: Array = places.call(dice)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = _mesh_of(what)
		many.instance_count = all.size()
		for n in all.size():
			many.set_instance_transform(n, all[n][0])
			many.set_instance_custom_data(n, Color(dice.randf(), float(n) / all.size(), all[n][1], 0.0))
		return many)


## What a crowd is made of is in its name: trees, tongues of fire, light or shadow, cards
## for clouds and steam, and otherwise leaves.
static func _mesh_of(what: String) -> Mesh:
	if what.contains("trees"):
		return _tree_mesh()
	for word: String in ["volcano", "flames", "rays", "shadows"]:
		if what.contains(word):
			return tongue()
	for word: String in ["clouds", "steam"]:
		if what.contains(word):
			return card()
	return leaf()


func show_part(mesh: Mesh, paint: Material, on: Node3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on == _turning else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(part)
	return part


func show_many(many: MultiMesh, paint: Material, on: Node3D) -> MultiMeshInstance3D:
	var part := MultiMeshInstance3D.new()
	part.multimesh = many
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(part)
	return part


## A ball of flat facets. The normal of each corner is the way to the middle of its facet.
static func ball_mesh() -> Mesh:
	return shared("ball", func() -> Mesh: return _facets(6, func(_way: Vector3) -> float: return 1.0))


static func _star_mesh() -> Mesh:
	return shared("star", func() -> Mesh: return _facets(1, func(_way: Vector3) -> float: return 0.13))


## An icosahedron with every side cut into cells * cells, and moved out this far.
static func _facets(cells: int, far: Callable) -> ArrayMesh:
	const G := 1.618034
	var tips: Array[Vector3] = [Vector3(-1, G, 0), Vector3(1, G, 0), Vector3(-1, -G, 0), Vector3(1, -G, 0), Vector3(0, -1, G), Vector3(0, 1, G), Vector3(0, -1, -G), Vector3(0, 1, -G), Vector3(G, 0, -1), Vector3(G, 0, 1), Vector3(-G, 0, -1), Vector3(-G, 0, 1)]
	var sides := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 20:
		var a := tips[sides[side * 3]]
		var b := tips[sides[side * 3 + 1]]
		var c := tips[sides[side * 3 + 2]]
		var spot := func(i: int, j: int) -> Vector3: return (a + (b - a) * i / cells + (c - a) * j / cells).normalized()
		for i in cells:
			for j in cells - i:
				for upper in (2 if i + j < cells - 1 else 1):
					var three: Array[Vector3] = [spot.call(i + 1, j), spot.call(i, j), spot.call(i, j + 1)]
					if upper:
						three = [spot.call(i + 1, j), spot.call(i, j + 1), spot.call(i + 1, j + 1)]
					tool.set_normal((three[0] + three[1] + three[2]).normalized())
					for corner in three:
						tool.add_vertex(corner * far.call(corner))
	return tool.commit()


## A trunk and a round crown, one high.
static func _tree_mesh() -> Mesh:
	return shared("tree", func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_uv(Vector2.ZERO)
		for n in 4:
			var a := Vector3(cos(TAU * n / 4.0), 0, sin(TAU * n / 4.0)) * 0.08
			var b := Vector3(cos(TAU * (n + 1) / 4.0), 0, sin(TAU * (n + 1) / 4.0)) * 0.08
			tool.set_normal((a + b).normalized())
			for corner: Vector3 in [a, b + Vector3.UP * 0.5, b, a, a + Vector3.UP * 0.5, b + Vector3.UP * 0.5]:
				tool.add_vertex(corner)
		tool.set_uv(Vector2.RIGHT)
		var head := _facets(1, func(_way: Vector3) -> float: return 1.0).surface_get_arrays(0)
		var corners: PackedVector3Array = head[Mesh.ARRAY_VERTEX]
		var ways: PackedVector3Array = head[Mesh.ARRAY_NORMAL]
		for n in corners.size():
			tool.set_normal(ways[n])
			tool.add_vertex(corners[n] * Vector3(0.36, 0.38, 0.36) + Vector3.UP * 0.66)
		return tool.commit())


## A square card, one across. The crown, clouds and steam are drawn on it.
static func card() -> Mesh:
	return shared("card", func() -> Mesh: return QuadMesh.new())


## A card that stands on its foot.
static func tongue() -> Mesh:
	return shared("tongue", func() -> Mesh:
		var made := QuadMesh.new()
		made.center_offset = Vector3(0, 0.5, 0)
		return made)


## Two painted cards that cross.
static func leaf() -> Mesh:
	return shared("leaf", func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for turn in 2:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				tool.set_normal(Vector3.UP)
				tool.set_uv(Vector2(corner.x, 1.0 - corner.y))
				tool.add_vertex(Vector3(0, corner.y, corner.x - 0.5) if turn else Vector3(corner.x - 0.5, corner.y, 0))
		return tool.commit())


## Ribbons of wind that run round it, all in one mesh. UV.x runs round each and UV.y across.
static func ribbon_mesh(alone: bool) -> Mesh:
	return shared("ribbons %s" % alone, func() -> Mesh:
		# The way it lies, how far out, where it starts, how long and how wide.
		var those := [[Vector3(-0.28, 1, 0.16), 1.14, 2.3, 4.8, 0.36], [Vector3(0.5, 1, 0.12), 1.08, 1.2, 3.9, 0.24], [Vector3(-0.4, 1, -0.5), 1.18, 5.2, 4.0, 0.2]]
		if alone:
			those = [[Vector3(0.2, 1, 0.1), 0.95, 0.0, 5.2, 0.42], [Vector3(-0.7, 0.8, 0.3), 0.87, 1.0, 5.0, 0.38], [Vector3(0.8, 0.6, -0.2), 0.80, 2.1, 4.7, 0.36], [Vector3(0.1, 0.5, 0.9), 0.90, 0.5, 4.6, 0.36], [Vector3(-0.4, 0.3, -0.9), 0.72, 3.0, 4.8, 0.32], [Vector3(1, 0.1, 0.3), 0.66, 1.4, 4.5, 0.3], [Vector3(-0.2, 1, -0.4), 0.55, 2.6, 5.0, 0.28]]
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		const CUTS := 26
		var from := 0
		for ribbon: Array in those:
			var lie := pointing((ribbon[0] as Vector3).normalized())
			for k in CUTS + 1:
				var along := float(k) / CUTS
				var a: float = ribbon[2] + ribbon[3] * along
				var wide: float = ribbon[4] * pow(sin(PI * clampf(along * 0.97 + 0.015, 0.0, 1.0)), 0.6)
				for edge in 2:
					tool.set_normal(lie * Vector3(cos(a), 0, sin(a)))
					tool.set_uv(Vector2(along, edge))
					tool.add_vertex(lie * Vector3(cos(a) * ribbon[1], sin(a * 2.0 + from) * 0.06 + (edge - 0.5) * wide, sin(a) * ribbon[1]))
			for k in CUTS:
				for corner: int in [0, 1, 2, 2, 1, 3]:
					tool.add_index(from + k * 2 + corner)
			from += (CUTS + 1) * 2
		return tool.commit())


## A hoop one from its middle and one high, that leans out a little.
static func hoop_mesh() -> Mesh:
	return shared("hoop", func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		const SIDES := 48
		for k in SIDES + 1:
			var a := TAU * k / SIDES
			for up in 2:
				tool.set_normal(Vector3(cos(a), 0, sin(a)))
				tool.set_uv(Vector2(float(k) / SIDES, up))
				tool.add_vertex(Vector3(cos(a), 0, sin(a)) * (1.0 + 0.06 * up) + Vector3.UP * up)
		for k in SIDES:
			for corner: int in [0, 1, 2, 2, 1, 3]:
				tool.add_index(k * 2 + corner)
		return tool.commit())


static func _gate_mesh() -> Mesh:
	return shared("gate", func() -> Mesh:
		var made := QuadMesh.new()
		made.size = Vector2.ONE * 2.5
		return made)
