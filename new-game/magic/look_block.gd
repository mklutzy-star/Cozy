class_name LookBlock
extends RefCounted
## How a spell looks where it stands as a wall or a pillar. Each ball is one piece of it,
## and the pieces join up: stones laid in courses, a slab of ice with crystals, a hedge, a
## sheet of falling water, a row of flames. No mix is named in here. What a piece is made of
## follows from what is solid in the spell, and everything else in the spell adds its own
## part: flames, moss and flowers, steam, clouds, wind, rays of light, shadow.
##
## Every part is as big as one cell, from -0.5 to 0.5 each way, and hangs on a node that is
## stretched to the room that the piece has in its wall.

const INK: Array[Color] = [Color(0.30, 0.17, 0.58), Color(0.13, 0.07, 0.28), Color(0.08, 0.045, 0.18), Color(0.03, 0.02, 0.08)]
const CLEAR: Array[Color] = [Color(1.0, 1.0, 1.0), Color(0.90, 0.97, 1.0), Color(0.74, 0.91, 0.98), Color(0.55, 0.80, 0.93)]
const SAND: Array[Color] = [Color(0.98, 0.90, 0.70), Color(0.88, 0.76, 0.52), Color(0.70, 0.56, 0.38), Color(0.55, 0.43, 0.30)]
const EMBERS: Array[Color] = [Color(1.0, 0.93, 0.74), Color(1.0, 0.76, 0.40), Color(0.94, 0.48, 0.18), Color(0.60, 0.22, 0.10)]
## How thick each thing without a body is, for the room that it has. No two are the same,
## so that one shows through the other.
const STEAM: Array[Color] = [Color(0.80, 0.86, 0.90), Color(0.88, 0.92, 0.95), Color(0.95, 0.97, 0.98), Color(1.0, 1.0, 1.0)]
## Which of the ways of `curtain.gdshader` each is drawn in. Steam drifts as shadow does,
## but upwards.
const DRAWN_AS := {"water": 0, "light": 1, "dark": 2, "wind": 3, "rain": 4, "fire": 5, "steam": 2}
const THICK := {"water": 1.0, "wind": 0.96, "rain": 0.86, "dark": 0.76, "steam": 0.7, "light": 0.5, "fire": 0.4}


## What the piece itself is made of: "stones", "mud", "ice", "leaves", "water", or "" for
## what has no body at all.
static func made_of(ball: Ball) -> String:
	if ball.has("earth"):
		return "" if ball.can("dust") else ("mud" if ball.can("mud") else "stones")
	if ball.can("chill"):
		return "ice"
	if ball.has("nature"):
		return "leaves"
	return "water" if ball.has("water") and not ball.has("fire") else ""


static func build(look: SpellLook) -> void:
	var ball := look.ball
	var on := Node3D.new()
	on.scale = look.room
	look.inner().add_child(on)
	var body := made_of(ball)
	var hard := body != "" and body != "water"
	match body:
		"stones":
			_solid(look, on, LookMeshes.stones(look.kind(), look.is_top, look.ends()), 0, 0.0)
		"ice":
			_solid(look, on, LookMeshes.crystals(look.kind(), look.is_top, look.ends()), 1, 0.0)
		"leaves":
			_solid(look, on, LookMeshes.block(), 2, 0.5)
		"mud":
			_solid(look, on, LookMeshes.block(), 3, 0.32)
		"water":
			var tones: Array = SpellLook.TONES.water
			if ball.has("dark") and not ball.has("light"):
				tones = INK
			elif ball.has("light"):
				tones = CLEAR
			_curtain(look, on, "water", tones, 0.5 if ball.can("lens") else 0.0)
	if ball.has("fire"):
		_fire(look, on, hard, body)
	elif ball.can("chill") and look.is_top:
		look.show_many(look.crowd("block clouds", _cloud_places), look.skin("cloud", func() -> Dictionary: return {"snow": 1.0}, "snow"), on)
	if ball.has("nature"):
		var night := ball.can("night_flowers")
		var grows := "hedge" if body == "leaves" else ("ivy" if hard else "loose")
		look.show_many(look.crowd("block %s %s" % [grows, night], _plant_places.bind(grows, night)), look.skin_of_plants(), on)
		if hard and look.is_top:
			look.show_many(look.crowd("block flowers %s" % night, _plant_places.bind("top", night)), look.skin_of_plants(), on)
	if ball.has("wind") and not ball.can("chill"):
		var tones: Array = SpellLook.TONES.wind
		if ball.can("dust"):
			tones = SAND
		elif ball.has("fire") and not ball.has("water"):
			tones = EMBERS
		if body == "":
			_curtain(look, on, "wind", tones, 0.0 if ball.can("dust") else 0.5)
		look.show_part(_ribbons(look.kind() % 2), look.skin("gust", func() -> Dictionary: return {"pale": SpellLook.tone(tones[0]), "tone": SpellLook.tone(tones[1]), "dark": SpellLook.tone(tones[2]), "cells": Vector2(2, 3), "torn": 0.1, "speed": 1.5, "pixels": Vector2(26, 9)}, "wall"), on)
	if ball.has("light"):
		if body == "" and not ball.has("fire"):
			_curtain(look, on, "light", SpellLook.TONES.light, 0.0)
		if look.is_top:
			look.show_many(look.crowd("block rays", _ray_places), look.skin("ray", func() -> Dictionary: return {"tone": Vector3(1.0, 0.86, 0.48), "along": 9.0, "head": 0.02, "tail": 0.3}, "wall"), on)
	if ball.has("dark") and body == "" and not ball.can("black_fire"):
		_curtain(look, on, "dark", SpellLook.TONES.dark, 0.0)
	if on.get_child_count() == 0:
		# Only space, or dust that the wind has not got hold of.
		var tones: Array = SpellLook.TONES.space
		_curtain(look, on, "wind", SAND if ball.can("dust") else tones, 0.0)


## Fire by itself is a row of flames. On something solid it burns along the top, and with
## water it is steam, or rain where there is wind as well.
static func _fire(look: SpellLook, on: Node3D, hard: bool, body: String) -> void:
	var ball := look.ball
	if ball.has("water") and ball.has("wind"):
		if look.is_top:
			look.show_many(look.crowd("block clouds", _cloud_places), look.skin("cloud", func() -> Dictionary: return {"rain": 1.0, "top": Vector3(0.80, 0.85, 0.92), "middle": Vector3(0.64, 0.70, 0.80), "low": Vector3(0.50, 0.56, 0.67)}, "rain"), on)
		if not hard:
			_curtain(look, on, "rain", SpellLook.TONES.water, 0.0)
	elif ball.has("water"):
		if not hard:
			_curtain(look, on, "steam", STEAM, 0.25)
		if not hard or look.is_top:
			look.show_many(look.crowd("block steam %s" % hard, _steam_places.bind(hard)), look.skin("cloud", func() -> Dictionary: return {"steam": 1.0, "middle": Vector3(0.93, 0.95, 0.97)}, "steam"), on)
	elif not hard:
		var hue: Array = SpellLook.FLAMES["black" if ball.can("black_fire") else ("flare" if ball.has("light") else "plain")]
		_curtain(look, on, "fire", ([hue[0]] if ball.can("black_fire") else [hue[0].lerp(Color.WHITE, 0.5)]) + hue, 0.0)
		look.show_many(look.crowd("block flames", _flame_places.bind("row")), _flames(look), on)
	else:
		if look.is_top:
			look.show_many(look.crowd("block flames top", _flame_places.bind("top")), _flames(look), on)
		elif body == "leaves":
			look.show_many(look.crowd("block flames sides", _flame_places.bind("sides")), _flames(look), on)


static func _flames(look: SpellLook) -> ShaderMaterial:
	return look.skin("flames", func() -> Dictionary:
		var hue: Array = SpellLook.FLAMES["black" if look.ball.can("black_fire") else ("flare" if look.ball.has("light") else "plain")]
		return {"tones": SpellLook.as_tones([hue[0].lerp(Color.WHITE, 0.5) if not look.ball.can("black_fire") else hue[0]] + hue), "pixels": Vector2(12, 20)}, "wall")


## A part with a body: 0 for stones, 1 for ice, 2 for leaves and 3 for mud.
static func _solid(look: SpellLook, on: Node3D, mesh: Mesh, what: int, bulge: float) -> void:
	var part := look.show_part(mesh, look.skin("block", func() -> Dictionary:
		var values := {"made_of": what, "bulge": bulge}
		for element in Ball.ELEMENTS:
			values["bright" if element == "light" else element] = float(look.ball.much(element)) / look.ball.count()
		values.erase("space")
		return values, str(what)), on)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_place(look, part)


## A part without a body, drawn on the sides of a block.
static func _curtain(look: SpellLook, on: Node3D, what: String, tones: Array, thin: float) -> void:
	var part := look.show_part(LookMeshes.block(), look.skin("curtain", func() -> Dictionary: return {
		"made_of": DRAWN_AS[what],
		"tones": SpellLook.as_tones(tones),
		"thin": thin,
		"sinks": -1.1 if what == "steam" else 0.3,
		"swell": 0.06 if what == "water" else 0.0}, what), on)
	part.scale.z = THICK[what]
	_place(look, part)


static func _place(look: SpellLook, part: GeometryInstance3D) -> void:
	part.set_instance_shader_parameter("place", look.place)
	part.set_instance_shader_parameter("room", look.room)
	part.set_instance_shader_parameter("edge", look.edges())


# --- Where things are on a piece -----------------------------------------------------------

## Tongues of fire: a row that stands on the ground, small ones along the top of something
## solid, or a few on its sides.
static func _flame_places(dice: RandomNumberGenerator, where: String) -> Array:
	var places: Array = []
	var many: int = {"row": 7, "top": 5, "sides": 4}[where]
	for n in many:
		var along := (n + dice.randf_range(0.2, 0.8)) / many - 0.5
		var tall := dice.randf_range(1.05, 1.75)
		var at := Vector3(along, -0.5, dice.randf_range(-0.3, 0.3))
		match where:
			"top":
				tall = dice.randf_range(0.4, 0.8)
				at.y = 0.46
			"sides":
				tall = dice.randf_range(0.3, 0.55)
				at = Vector3(along, dice.randf_range(-0.4, 0.2), 0.55 if n % 2 else -0.55)
		places.append([Transform3D(Basis.from_scale(Vector3(tall * 0.5, tall, tall * 0.5)), at), 0])
	return places


## Leaves and flowers: all over a hedge, hanging down stones as ivy, standing on top, or
## loose in the air.
static func _plant_places(dice: RandomNumberGenerator, where: String, night: bool) -> Array:
	var places: Array = []
	var flowers := SpellLook.NIGHT_FLOWERS if night else SpellLook.FLOWERS
	var many: int = {"hedge": 22, "ivy": 8, "top": 8, "loose": 9}[where]
	for n in many:
		var front := 1.0 if n % 2 else -1.0
		var at := Vector3(dice.randf_range(-0.5, 0.5), dice.randf_range(-0.45, 0.4), front * 0.5)
		var way := Vector3(dice.randf_range(-0.4, 0.4), dice.randf_range(0.5, 1.0), front * 0.9)
		var is_flower := dice.randf() < 0.36
		var tall := dice.randf_range(0.34, 0.52)
		match where:
			"ivy":
				is_flower = dice.randf() < 0.15
				at.y = dice.randf_range(-0.2, 0.5)
				way = Vector3(dice.randf_range(-0.5, 0.5), -1.0, front * 0.35)
			"top":
				is_flower = dice.randf() < 0.7
				at = Vector3(dice.randf_range(-0.5, 0.5), 0.5, dice.randf_range(-0.4, 0.4))
				way = Vector3(dice.randf_range(-0.2, 0.2), 1.0, dice.randf_range(-0.2, 0.2))
				tall = dice.randf_range(0.3, 0.5)
			"loose":
				at.z *= dice.randf()
				way = Vector3(dice.randf_range(-1.0, 1.0), dice.randf_range(-0.2, 1.0), dice.randf_range(-1.0, 1.0))
				tall = dice.randf_range(0.22, 0.34)
			"hedge":
				if n >= many - 6:
					# And some stand on top of it.
					at = Vector3(dice.randf_range(-0.5, 0.5), 0.5, dice.randf_range(-0.4, 0.4))
					way = Vector3(dice.randf_range(-0.3, 0.3), 1.0, dice.randf_range(-0.3, 0.3))
		var cell: int = flowers[dice.randi() % flowers.size()] if is_flower else SpellLook.LEAVES[dice.randi() % SpellLook.LEAVES.size()]
		var wide := tall * (0.5 if cell < Growth.TALL_CELLS else 1.0)
		places.append([Transform3D((SpellLook.pointing(way.normalized()) * Basis(Vector3.UP, dice.randf() * TAU)).scaled_local(Vector3(wide, tall, wide)), at), cell])
	return places


static func _cloud_places(dice: RandomNumberGenerator) -> Array:
	var places: Array = []
	for n in 2:
		places.append([Transform3D(Basis.from_scale(Vector3.ONE * dice.randf_range(0.75, 1.0)), Vector3(-0.25 + 0.5 * n + dice.randf_range(-0.1, 0.1), dice.randf_range(0.85, 1.1), dice.randf_range(-0.2, 0.2))), 0])
	return places


## Steam fills the piece where that is all there is, and only rises off something solid.
static func _steam_places(dice: RandomNumberGenerator, hard: bool) -> Array:
	var places: Array = []
	for n in (4 if hard else 8):
		places.append([Transform3D(Basis.from_scale(Vector3.ONE * dice.randf_range(0.5, 0.85)), Vector3(dice.randf_range(-0.42, 0.42), dice.randf_range(0.45, 0.7) if hard else dice.randf_range(-0.45, 0.3), dice.randf_range(-0.3, 0.3))), 0])
	return places


static func _ray_places(dice: RandomNumberGenerator) -> Array:
	var places: Array = []
	for n in 3:
		var tall := dice.randf_range(1.0, 1.9)
		places.append([Transform3D(Basis.from_scale(Vector3(0.2, tall, 0.2)), Vector3((n + dice.randf_range(0.2, 0.8)) / 3.0 - 0.5, 0.1, dice.randf_range(-0.2, 0.2))), 0])
	return places


## Bands of wind that run along both sides of a piece, and on into the next one.
static func _ribbons(which: int) -> Mesh:
	return SpellLook.shared("block ribbons %d" % which, func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		const CUTS := 10
		var from := 0
		# How deep in the wall it runs, how high, how wide it is and how many waves it has.
		var bands := [[0.56, 0.2, 0.2, 1.0], [-0.56, -0.24, 0.17, 2.0]] if which == 0 else [[0.56, -0.3, 0.15, 2.0], [-0.56, 0.1, 0.22, 1.0]]
		for band: Array in bands:
			for k in CUTS + 1:
				var along := float(k) / CUTS
				for edge in 2:
					tool.set_normal(Vector3(0, 0, signf(band[0])))
					tool.set_uv(Vector2(along, edge))
					tool.add_vertex(Vector3(along - 0.5, band[1] + sin(along * TAU * band[3]) * 0.07 + (edge - 0.5) * band[2], band[0]))
			for k in CUTS:
				for corner: int in [0, 1, 2, 2, 1, 3]:
					tool.add_index(from + k * 2 + corner)
			from += (CUTS + 1) * 2
		return tool.commit())
