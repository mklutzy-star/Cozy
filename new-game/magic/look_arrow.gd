class_name LookArrow
extends RefCounted
## How a spell looks with Bolt: an arrow of whatever is in it, that points the way it flies.
## What is solid in it makes the head: a shard of stone, an icicle, a thorn. Otherwise it is
## a dart of fire, water, light or shadow. Everything else in the spell trails behind it or
## winds round it.
##
## It is built along y, in radii, from its tail at -LONG to its point at LONG.

const LONG := 2.6
const WIDE := 1.8
## The skin of a force field round one.
const SKIN := Vector3(0.95, 2.85, 0.95)


static func build(look: SpellLook) -> void:
	var ball := look.ball
	var on := look.inner()
	var body := LookBlock.made_of(ball)
	var tones: Array = SpellLook.tones(ball)
	var is_steam := ball.has("fire") and ball.has("water") and not ball.has("wind")
	if ball.can("dust"):
		tones = LookBlock.SAND
	elif is_steam:
		tones = LookBlock.STEAM
	if body != "" and body != "water":
		var room := Vector3(WIDE, LONG, WIDE)
		var head := look.show_part(LookMeshes.arrow(), look.skin("block", func() -> Dictionary:
			var values := {"made_of": ["stones", "ice", "leaves", "mud"].find(body), "bulge": 0.0}
			for element in Ball.ELEMENTS:
				values["bright" if element == "light" else element] = float(ball.much(element)) / ball.count()
			values.erase("space")
			return values, "arrow"), on)
		head.scale = room
		head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		head.set_instance_shader_parameter("room", room)
	else:
		# A dart of something that runs.
		var dart := look.show_part(LookMeshes.dart(), look.skin("beam", func() -> Dictionary: return {"tones": SpellLook.as_tones(tones), "speed": 5.0, "round_it": 6.0}, "arrow"), on)
		dart.scale = Vector3(WIDE, LONG, WIDE)
	if is_steam:
		look.show_many(look.crowd("arrow steam", _steam_places), look.skin("cloud", func() -> Dictionary: return {"steam": 1.0, "middle": Vector3(0.93, 0.95, 0.97)}, "steam"), on)
	if ball.has("fire") and not ball.has("water"):
		look.show_many(look.crowd("arrow flames", _tail_places), look.skin("flames", func() -> Dictionary:
			var hue: Array = SpellLook.FLAMES["black" if ball.can("black_fire") else ("flare" if ball.has("light") else "plain")]
			return {"tones": SpellLook.as_tones([hue[0].lerp(Color.WHITE, 0.5) if not ball.can("black_fire") else hue[0]] + hue), "pixels": Vector2(9, 16), "foot": 0.0}, "arrow"), on)
	if ball.has("dark") and not ball.can("black_fire"):
		look.show_many(look.crowd("arrow shadows", _tail_places), look.skin("flames", func() -> Dictionary: return {"tones": SpellLook.as_tones([SpellLook.SHADES[2]] + SpellLook.SHADES), "pixels": Vector2(9, 16), "foot": 0.0, "fast": 0.6}, "shadow"), on)
	if ball.has("nature"):
		look.show_many(look.crowd("arrow feathers %s" % ball.can("night_flowers"), _feather_places.bind(ball.can("night_flowers"))), look.skin_of_plants(), on)
	if ball.has("wind") and not ball.can("chill"):
		var winds := look.show_part(SpellLook.ribbon_mesh(false), look.skin("gust", func() -> Dictionary: return {"pale": SpellLook.tone(Color(1.0, 1.0, 0.98)), "tone": SpellLook.tone(Color(0.88, 0.91, 0.89)), "dark": SpellLook.tone(Color(0.68, 0.74, 0.76)), "cells": Vector2(4, 3), "torn": 0.12, "speed": 2.4, "pixels": Vector2(90, 9)}, "arrow"), on)
		winds.scale = Vector3(0.5, LONG * 0.62, 0.5)
		winds.position.y = -0.4
	if ball.has("light"):
		look.show_many(look.crowd("arrow rays", _ray_places), look.skin("ray", func() -> Dictionary: return {"tone": Vector3(1.0, 0.86, 0.48), "along": 7.0, "head": 0.3, "tail": 0.3}, "arrow"), on)


## Tongues that stream out behind it.
static func _tail_places(dice: RandomNumberGenerator) -> Array:
	var places: Array = []
	for n in 4:
		var long := LONG * dice.randf_range(1.0, 1.5) * (1.0 if n == 0 else 0.62)
		var wide := long * 0.46
		var lean := Vector3(dice.randf_range(-0.16, 0.16), -1.0, dice.randf_range(-0.16, 0.16)) if n else Vector3.DOWN
		places.append([Transform3D(SpellLook.pointing(lean.normalized()).scaled_local(Vector3(wide, long, wide)), Vector3(0, LONG * (0.55 - 0.3 * n), 0)), 0])
	return places


## Puffs that it leaves behind.
static func _steam_places(dice: RandomNumberGenerator) -> Array:
	var places: Array = []
	for n in 5:
		places.append([Transform3D(Basis.from_scale(Vector3.ONE * dice.randf_range(0.5, 0.9) * (0.6 + 0.12 * n)), Vector3(dice.randf_range(-0.2, 0.2), LONG * (0.1 - 0.32 * n), dice.randf_range(-0.2, 0.2))), 0])
	return places


## Leaves for feathers.
static func _feather_places(dice: RandomNumberGenerator, night: bool) -> Array:
	var places: Array = []
	var flowers := SpellLook.NIGHT_FLOWERS if night else SpellLook.FLOWERS
	for n in 4:
		var turn := TAU * n / 3.0 + dice.randf()
		var cell: int = SpellLook.LEAVES[n % SpellLook.LEAVES.size()] if n < 3 else flowers[dice.randi() % flowers.size()]
		var tall := 1.0 if n < 3 else 0.8
		var way := Vector3(cos(turn) * 0.75, -1.0, sin(turn) * 0.75) if n < 3 else Vector3.DOWN
		places.append([Transform3D(SpellLook.pointing(way.normalized()).scaled_local(Vector3(tall * (0.5 if cell < Growth.TALL_CELLS else 1.0), tall, tall * 0.5)), Vector3(0, -LONG * (0.72 if n < 3 else 0.95), 0)), cell])
	return places


## A star at its point.
static func _ray_places(_dice: RandomNumberGenerator) -> Array:
	var places: Array = []
	for n in 3:
		var way := Vector3.UP.rotated(Vector3.BACK, TAU * n / 6.0 + 0.5).rotated(Vector3.UP, n * 2.1)
		places.append([Transform3D(SpellLook.pointing(way).scaled_local(Vector3(0.32, 2.2, 0.32)), Vector3(0, LONG * 0.55, 0) - way * 1.1), 0])
	return places
