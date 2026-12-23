class_name FleckRecipes
extends RefCounted
## What Flecks can play. Each is a list of layers, and a layer is one sort of square:
##
##   many           how many, for one that is as big as usual
##   shape, reach   where they begin: "ball", "disc", "ring", "line" or "wall", and how far out.
##                  In "jets" and "rays" those of one jet or ray stay in a row, and so do those of
##                  each of the "comets", which go round in arcs. `tapers` says how much thinner
##                  the end of it is. `low` and `tall` are how high up they begin, and `hollow`
##                  leaves the middle empty
##   way, speed     which way they go, in m/s: "up", "out", "aside", "ahead", "down", "in", "any".
##                  `cone` scatters them, `lift` comes on top of it, straight up
##   drag, falls    how much the air slows them, and how hard they are pulled down. Below
##                  nothing they rise. `springs` is how much they bounce
##   life, at, over seconds that they live, when the first begins and how long until the last.
##                  With `even` they begin one after the other, so that they draw a line
##   front          they begin later the further out they are: it spreads at so many m/s
##   wide           pixels at first and at last. A pixel is 4 cm
##   tones, tone    their row in the palette, and where in it they begin: 0 is light, 3 is dark,
##                  -1 only for the moment that something hits. `darkens` by how much with age,
##                  `outer` by how much with how far out they begin, `quick` with their speed
##   picture        one of PICTURES. Without it, it is a plain square. "lit" is one that is lit
##                  from above. The others are drawn below, and look best 8 pixels wide
##   curl, whirl    they wind along their way, or go round the middle. In turns a second. A whirl
##                  that goes on with `even` draws a coil: `winds` is how steep, and times its life
##                  it has to be a whole number, or the coil doesn't close
##   tail, gap      each has so many behind it, so many seconds later
##   rim, wears     with a dark edge round all of them together, and it goes pixel by pixel
##   goes_on, lies, solid   again and again; flat on the ground; cubes
##   twin, groups   layers with the same `twin` go the same way; in so many rings, one by one
##   bands          stripes that wind round a whirl: how many, and how steep
##   bolt, crawl, field, spikes    see Flecks. `grows` is false for what doesn't get more squares when it
##                  is bigger

const PICTURES: Array[String] = ["lit", "puff", "lump", "wisp", "star", "leaf", "petal", "snow", "rain", "spark", "flower", "shard", "bubble", "chip", "flame"]
const PUFFS := ["puff", "lump", "wisp"]

## The brightest, only for a moment; four tones from light to dark; and the rim.
const TONES := {
	"fire": ["fffbe6", "fff2bd", "ffc24d", "f56b21", "b33317", "5e1a12"],
	"water": ["ffffff", "d9f5ff", "8ad6f7", "459fe0", "2a6cbd", "183f86"],
	"air": ["ffffff", "ffffff", "ecf3f2", "c9d9dc", "9ab1bb", "617c8b"],
	"ice": ["ffffff", "ecfbff", "b8e8ff", "7ccaf4", "4896d9", "24599e"],
	"lightning": ["ffffff", "f8f0ff", "dcb8ff", "a968ff", "6c37e2", "381a92"],
	"nature": ["f4ffc4", "e6f79e", "a1d15c", "6ba342", "426e2e", "274a20"],
	"earth": ["a8866a", "80614a", "6b4f36", "543d29", "402e1f", "261a11"],
	"cloud": ["ffffff", "eef3f8", "d5dee8", "b7c4d3", "97a7ba", "66768c"],
	"soot": ["c9beb3", "a89d94", "8b817a", "706863", "57514e", "403b3a"],
	"smoke": ["8a8d99", "6b7085", "575c70", "45475c", "333647", "20222e"],
	"steam": ["ffffff", "fbfdff", "ecf3f8", "d6e5ef", "b6ccdc", "7d9ab0"],
	"sand": ["fff4d6", "f5e3ba", "e3cb98", "cbb07e", "a88d62", "7d6748"],
	"gold": ["fffde0", "fffab3", "ffe666", "f5c738", "cc9924", "8a6212"],
	"petals": ["ffffff", "fff2e6", "ffbfd9", "fa99bf", "b3a6f2", "8a5a8f"],
	"crust": ["ffc24d", "f56b21", "a8351c", "4a2c28", "2e1f20", "191214"],
	"stone": ["b0aca6", "9e9991", "878279", "706b69", "5c5959", "3a3838"],
	"iron": ["a3a8bd", "6b7085", "4c4f5c", "404250", "333542", "1c1d26"],
	"snow": ["ffffff", "fbfdff", "e6f1fc", "c9dff4", "a4c4e5", "6b93c2"],
	"mud": ["8a6b4a", "6a4f32", "573f28", "45311e", "332416", "1f150c"],
	"rainbow": ["f2665c", "f5a04a", "f7dc5e", "7fcf73", "6aa6ee", "9a6be0"],
	"brick": ["ffd08a", "e8823c", "b8553a", "96432f", "763526", "4c2018"],
	"glass": ["ffffff", "f0fffa", "c4f0e4", "8fd6c8", "5aa89f", "2f6d6a"],
	"lit ice": ["ffffff", "f7f0ff", "d8ccff", "a89cff", "7466ee", "33269e"],
	"lit snow": ["c4f4ff", "8fe3ff", "46b9ff", "2f8bff", "2a5df2", "1b2f9e"],
	"moss": ["a9b85e", "86a046", "668236", "4c6a2b", "385222", "263a1a"],
	"wood": ["f0dcae", "d6b47e", "b18654", "865f38", "5f4226", "38260f"],
	"straw": ["fff3c2", "eed582", "d1b155", "a98a39", "7c6326", "4a3a14"],
}
const ROWS: Array[String] = ["fire", "water", "air", "ice", "lightning", "nature", "earth", "smoke", "steam", "sand", "gold", "petals", "crust", "stone", "iron", "snow", "mud", "glass", "cloud", "soot", "rainbow", "brick", "lit ice", "lit snow", "moss", "wood", "straw"]

## 1 is a tone lighter, 3 a tone darker.
const DRAWN := {
	"puff": ["..1111..", ".111112.", "11112222", "11222222", "12222222", "22222223", ".222233.", "..2233.."],
	"lump": ["...111..", ".1111222", "11112222", "11222222", ".2222222", "22222223", "2222233.", "..223..."],
	"wisp": ["........", "...11...", ".1111122", "11122222", "22222222", ".222223.", "...22...", "........"],
	"star": ["...11...", "...11...", "..1111..", "11111111", "11111111", "..1111..", "...11...", "...11..."],
	"leaf": ["........", ".....12.", "...1122.", "..11223.", "..1223..", ".2233...", ".3......", "........"],
	"petal": ["........", "...11...", "..1122..", "..1223..", "...23...", "........", "........", "........"],
	"snow": ["........", "...1....", ".1.1.1..", "..111...", ".11111..", "..111...", ".1.1.1..", "...1...."],
	"rain": ["...1....", "...1....", "...1....", "...2....", "...2....", "...2....", "........", "........"],
	"spark": ["........", "...1....", "...1....", ".11111..", "...1....", "...1....", "........", "........"],
	"flower": ["........", "..1.1...", ".11311..", "..333...", ".11311..", "..1.1...", "........", "........"],
	"shard": [".....1..", "....11..", "....12..", "...112..", "...123..", "..123...", "..23....", "..3....."],
	"bubble": ["........", "..1111..", ".1....2.", ".1.1..2.", ".1....3.", ".2....3.", "..2233..", "........"],
	"chip": ["........", "..111...", ".11222..", ".12223..", "..2333..", "...3....", "........", "........"],
	"flame": ["....1...", "...11...", "...111..", "..1122..", ".112222.", ".122223.", ".122223.", "..2233.."],
}


## Whether it lasts until somebody ends it.
static func goes_on(what: String) -> bool:
	return of(what).any(func(layer: Dictionary) -> bool: return layer.get("goes_on", false))


## How far off its squares can be, in metres.
static func reach_of(what: String) -> float:
	return FAR.get(what.get_slice(", ", 0), 4.0)


static func palette() -> ImageTexture:
	var drawn := Image.create_empty(6, ROWS.size(), false, Image.FORMAT_RGB8)
	for row in ROWS.size():
		for n in 6:
			drawn.set_pixel(n, row, Color(TONES[ROWS[row]][n] as String))
	return ImageTexture.create_from_image(drawn)


## The first is empty: that is a plain square.
static func pictures() -> ImageTexture:
	var drawn := Image.create_empty(8 * (PICTURES.size() + 1), 8, false, Image.FORMAT_R8)
	for n in range(1, PICTURES.size()):
		for y in 8:
			var line: String = DRAWN[PICTURES[n]][y]
			for x in 8:
				drawn.set_pixel(8 * (n + 1) + x, y, Color8(0 if line[x] == "." else int(line[x]), 0, 0))
	return ImageTexture.create_from_image(drawn)


const FAR := {"dust": 6.0}


## Everything there is to play.
static func names() -> Array[String]:
	var all: Array[String] = []
	all.assign(ALL.keys())
	return all


## The layers of an effect. "splash, water as mud" is the splash with mud for its water, so
## one recipe can do for many things. "splash, in the air" is without anything that lies on
## the ground or grows out of it.
static func of(what: String) -> Array:
	var parts := what.split(", ")
	var layers: Array = ALL.get(parts[0], [])
	for n in range(1, parts.size()):
		if parts[n] == "in the air":
			layers = layers.filter(func(layer: Dictionary) -> bool: return not layer.get("lies", false) and not layer.has("spikes"))
			continue
		var swap := parts[n].split(" as ")
		layers = layers.map(func(layer: Dictionary) -> Dictionary:
			if layer.tones != swap[0]:
				return layer
			var other := layer.duplicate()
			other.tones = swap[1]
			return other)
	return layers


const ALL := {
	# Burns on whatever is under it. As big as usual is a camp fire.
	"fire": [
		{"tones": "fire", "many": 72, "shape": "disc", "reach": 0.26, "way": "up", "speed": [0.9, 2.2], "pinch": 0.9, "drag": 0.6, "life": [0.4, 0.74], "wide": [10, 3], "tone": [0.4, 1.0], "outer": 0.9, "darkens": 2.0, "curl": [0.05, 1.7], "picture": "flame", "rim": true, "goes_on": true},
		{"tones": "fire", "many": 40, "shape": "disc", "reach": 0.16, "way": "up", "speed": [0.6, 1.5], "pinch": 0.6, "life": [0.2, 0.42], "wide": [5, 1], "tone": [-1.0, 0.0], "darkens": 1.4, "goes_on": true},
		{"tones": "fire", "many": 9, "shape": "jets", "jets": 5, "reach": 0.13, "low": 0.2, "way": "up", "speed": [1.9, 2.7], "life": [0.5, 0.75], "wide": [5, 1], "tone": [0.2, 0.7], "darkens": 2.2, "curl": [0.1, 1.3], "tail": 6, "gap": 0.03, "goes_on": true},
		{"tones": "fire", "many": 10, "shape": "disc", "reach": 0.22, "low": 0.5, "way": "up", "speed": [1.3, 2.2], "life": [0.8, 1.4], "wide": [1, 1], "tone": [0.5, 1.5], "darkens": 1.5, "curl": [0.16, 0.9], "goes_on": true},
		{"tones": "soot", "many": 9, "shape": "disc", "reach": 0.1, "low": 1.05, "way": "up", "speed": [0.8, 1.1], "life": [1.1, 1.6], "wide": [3, 8], "tone": [-0.2, 0.8], "curl": [0.14, 0.5], "picture": PUFFS, "wears": true, "goes_on": true},
	],
	# It comes off something that is wet and hot.
	"steam": [
		{"tones": "steam", "many": 70, "shape": "disc", "reach": 0.6, "low": 0.1, "way": "up", "speed": [0.5, 1.3], "drag": 0.5, "life": [1.2, 2.0], "wide": [5, 9], "tone": [-0.3, 1.0], "outer": 0.8, "curl": [0.16, 0.45], "picture": PUFFS, "rim": true, "wears": true, "goes_on": true},
	],
	# Something heavy falls into water: a crown leaps up, a drop jumps after it, and rings run out.
	"splash": [
		{"tones": "water", "many": 176, "shape": "jets", "jets": 11, "reach": 0.24, "way": "aside", "speed": [0.75, 1.9], "lift": [0.5, 4.4], "falls": 9.8, "life": [0.8, 0.95], "wide": [6, 3], "tapers": 0.65, "tone": [1.5, 2.2], "quick": -1.9, "rim": true},
		{"tones": "water", "many": 90, "shape": "ring", "reach": 0.24, "way": "aside", "speed": [0.6, 1.2], "lift": [0.3, 2.6], "falls": 9.8, "life": [0.45, 0.65], "wide": [5, 3], "tone": [1.0, 2.6]},
		{"tones": "water", "many": 40, "shape": "disc", "reach": 0.07, "way": "up", "speed": [0.8, 4.6], "falls": 9.8, "at": 0.24, "life": [0.6, 0.95], "wide": [5, 2], "tone": [0.0, 1.4], "picture": "lit"},
		{"tones": "water", "many": 60, "shape": "ring", "reach": 0.25, "way": "aside", "speed": 2.6, "drag": 2.0, "life": [0.5, 0.75], "wide": [4, 2], "tone": [-1.0, 0.6], "wears": true, "lies": true},
		{"tones": "water", "many": 50, "shape": "ring", "reach": 0.15, "way": "aside", "speed": 1.7, "drag": 1.6, "at": 0.25, "life": [0.5, 0.8], "wide": [3, 2], "tone": [-1.0, 0.6], "wears": true, "lies": true},
		{"tones": "water", "many": 30, "shape": "disc", "reach": 0.2, "way": "aside", "speed": [0.8, 3.0], "lift": [2.0, 5.0], "falls": 9.8, "springs": 0.25, "life": [0.7, 1.1], "wide": [2, 1], "tone": [-1.0, 1.0]},
	],
	# Rings run out from whatever stands in water, and it drips.
	"ripples": [
		{"tones": "water", "many": 150, "shape": "ring", "reach": 0.82, "way": "aside", "speed": 0.42, "life": 1.2, "groups": 3, "over": 1.2, "wide": [3, 2], "tone": [0.4, 2.0], "wears": true, "lies": true, "goes_on": true},
		{"tones": "water", "many": 200, "shape": "disc", "reach": 0.9, "way": "up", "speed": 0.0, "life": [0.5, 1.0], "wide": [4, 4], "tone": [1.6, 3.2], "wears": true, "lies": true, "goes_on": true},
		{"tones": "water", "many": 9, "shape": "ring", "reach": 0.78, "low": 0.2, "way": "up", "speed": 0.0, "falls": 9.8, "life": [0.2, 0.24], "wide": [2, 2], "tone": [0.0, 1.0], "goes_on": true},
	],
	# Something comes down on bare ground: crumbs, and a little dust.
	"clods": [
		{"tones": "earth", "many": 30, "shape": "disc", "reach": 0.32, "way": "aside", "speed": [0.2, 1.3], "lift": [0.9, 2.8], "falls": 9.8, "springs": 0.22, "life": [0.7, 1.2], "wide": [4, 3], "tone": [0.0, 1.6], "solid": true},
		{"tones": "sand", "many": 14, "shape": "ring", "reach": 0.26, "way": "aside", "speed": [0.6, 1.6], "drag": 3.0, "life": [0.4, 0.8], "wide": [4, 8], "tone": [0.6, 1.8], "picture": PUFFS, "wears": true},
	],
	# A pane flies out of its frame. Its middle is a metre and a bit over where this plays.
	"shatters": [
		{"tones": "glass", "many": 34, "shape": "wall", "reach": 0.32, "low": 0.8, "tall": 0.8, "way": "ahead", "speed": [0.3, 2.6], "cone": 0.5, "lift": [0.0, 1.4], "falls": 9.8, "springs": 0.22, "life": [0.6, 1.1], "wide": [8, 8], "tone": [-0.8, 1.6], "picture": ["shard", "chip", "shard"]},
		{"tones": "glass", "many": 60, "shape": "wall", "reach": 0.34, "low": 0.8, "tall": 0.8, "way": "ahead", "speed": [0.3, 3.4], "cone": 0.6, "lift": [0.0, 1.8], "falls": 9.8, "springs": 0.3, "life": [0.5, 1.2], "wide": [2, 1], "tone": [-1.0, 1.0]},
		{"tones": "glass", "many": 7, "shape": "wall", "reach": 0.3, "low": 0.85, "tall": 0.7, "way": "up", "speed": 0.0, "over": 0.12, "life": [0.1, 0.18], "wide": [16, 16], "tone": -1.0, "picture": "star"},
	],
	# Dry ground is carried off.
	"dust": [
		{"tones": "sand", "many": 46, "shape": "disc", "reach": 0.9, "low": 0.08, "way": "ahead", "speed": [0.6, 3.6], "cone": 0.35, "lift": [0.1, 1.0], "drag": 0.9, "over": 0.5, "life": [0.7, 1.4], "wide": [3, 11], "tone": [0.2, 1.8], "picture": PUFFS, "wears": true},
		{"tones": "sand", "many": 80, "shape": "disc", "reach": 1.0, "low": 0.02, "way": "ahead", "speed": [0.8, 4.4], "cone": 0.35, "lift": [0.2, 1.4], "drag": 0.8, "over": 0.6, "life": [0.5, 1.2], "wide": [2, 1], "tone": [-0.4, 1.6]},
	],
	# A blow lands: for a moment there is a star.
	"strikes": [
		{"tones": "gold", "many": 1, "shape": "ball", "way": "up", "speed": 0.0, "life": 0.17, "wide": [12, 7], "tone": -1.0, "picture": "star", "grows": false},
		{"tones": "gold", "many": 24, "shape": "rays", "rays": 8, "reach": 0.18, "way": "out", "speed": [1.6, 4.4], "drag": 7.0, "life": [0.17, 0.26], "wide": [2, 1], "tone": [-1.0, 0.6], "darkens": 1.4},
	],
	# What flies off whatever has been hit. tags.json says which of these is for what.
	"sparks": [
		{"tones": "fire", "many": 20, "shape": "ball", "reach": 0.04, "way": "up", "cone": 1.1, "speed": [1.4, 5.4], "lift": [0.2, 1.6], "drag": 0.8, "falls": 9.8, "springs": 0.4, "life": [0.35, 0.8], "wide": [1, 1], "tone": [-1.0, 0.8], "darkens": 2.2, "tail": 3, "gap": 0.02},
		{"tones": "fire", "many": 8, "shape": "ball", "reach": 0.03, "way": "up", "cone": 1.4, "speed": [0.4, 1.6], "life": [0.1, 0.2], "wide": [3, 1], "tone": -1.0},
	],
	"splinters": [
		{"tones": "wood", "many": 13, "shape": "ball", "reach": 0.07, "way": "up", "cone": 1.0, "speed": [1.0, 3.6], "lift": [0.5, 1.8], "falls": 9.8, "springs": 0.25, "life": [0.5, 0.9], "wide": [2, 1], "tone": [0.4, 2.4], "tail": 3, "gap": 0.018},
		{"tones": "wood", "many": 7, "shape": "ball", "reach": 0.07, "way": "up", "cone": 1.0, "speed": [0.8, 2.6], "lift": [0.6, 1.8], "falls": 9.8, "springs": 0.25, "life": [0.6, 1.0], "wide": [5, 5], "tone": [0.6, 1.8], "picture": "shard"},
		{"tones": "wood", "many": 16, "shape": "ball", "reach": 0.08, "way": "up", "cone": 1.2, "speed": [0.6, 3.6], "lift": [0.3, 1.8], "falls": 9.8, "springs": 0.3, "life": [0.4, 0.8], "wide": [1, 1], "tone": [0.2, 2.6]},
	],
	"crumbs": [
		{"tones": "stone", "many": 7, "shape": "ball", "reach": 0.05, "way": "up", "cone": 1.0, "speed": [0.6, 2.6], "lift": [0.3, 1.5], "falls": 9.8, "springs": 0.28, "life": [0.6, 1.0], "wide": [2, 1], "tone": [0.0, 1.8], "solid": true},
		{"tones": "stone", "many": 18, "shape": "ball", "reach": 0.05, "way": "up", "cone": 1.2, "speed": [0.6, 3.2], "lift": [0.2, 1.6], "falls": 9.8, "springs": 0.3, "life": [0.4, 0.8], "wide": [1, 1], "tone": [-0.8, 1.8]},
		{"tones": "fire", "many": 14, "shape": "ball", "reach": 0.03, "way": "up", "cone": 1.2, "speed": [1.4, 5.0], "falls": 9.8, "springs": 0.4, "life": [0.25, 0.55], "wide": [1, 1], "tone": [-1.0, 0.6], "darkens": 1.8, "tail": 2, "gap": 0.02},
		{"tones": "stone", "many": 5, "shape": "ball", "reach": 0.06, "way": "up", "cone": 0.8, "speed": [0.3, 1.0], "drag": 2.0, "life": [0.35, 0.7], "wide": [3, 7], "tone": [-0.4, 0.8], "picture": PUFFS, "wears": true},
	],
	"straws": [
		{"tones": "straw", "many": 17, "shape": "ball", "reach": 0.12, "way": "up", "cone": 1.3, "speed": [1.2, 3.6], "lift": [0.2, 1.4], "drag": 2.0, "falls": 4.5, "life": [0.7, 1.3], "wide": [1, 1], "tone": [0.0, 2.6], "curl": [0.04, 0.9], "tail": 3, "gap": 0.024},
		{"tones": "straw", "many": 22, "shape": "ball", "reach": 0.12, "way": "up", "cone": 1.3, "speed": [0.6, 2.8], "lift": [0.2, 1.2], "drag": 2.6, "falls": 4.0, "life": [0.6, 1.3], "wide": [1, 1], "tone": [-0.4, 2.4], "curl": [0.05, 1.3]},
		{"tones": "straw", "many": 5, "shape": "ball", "reach": 0.1, "way": "up", "cone": 1.2, "speed": [0.6, 2.2], "lift": [0.3, 1.2], "drag": 2.2, "falls": 4.0, "life": [0.7, 1.3], "wide": [4, 4], "tone": [0.6, 2.0], "picture": "shard", "curl": [0.06, 1.0]},
	],
	"leaves": [
		{"tones": "nature", "many": 20, "shape": "ball", "reach": 0.2, "way": "up", "cone": 1.3, "speed": [0.5, 2.2], "lift": [0.2, 1.2], "drag": 2.2, "falls": 2.6, "life": [0.9, 1.7], "wide": [6, 6], "tone": [-0.4, 1.6], "picture": "leaf", "curl": [0.1, 0.9]},
		{"tones": "nature", "many": 16, "shape": "ball", "reach": 0.18, "way": "up", "cone": 1.3, "speed": [0.5, 2.4], "drag": 2.4, "falls": 3.4, "life": [0.6, 1.2], "wide": [2, 1], "tone": [-0.4, 1.8]},
	],
	"fluff": [
		{"tones": "cloud", "many": 26, "shape": "ball", "reach": 0.12, "way": "up", "cone": 1.3, "speed": [0.4, 1.9], "drag": 3.0, "falls": 1.4, "life": [0.6, 1.3], "wide": [2, 1], "tone": [0.4, 2.2], "curl": [0.05, 0.9]},
		{"tones": "sand", "many": 6, "shape": "ball", "reach": 0.08, "way": "up", "cone": 0.8, "speed": [0.2, 0.7], "drag": 2.0, "life": [0.35, 0.7], "wide": [3, 7], "tone": [0.2, 1.4], "picture": PUFFS, "wears": true},
	],
	# An arrow breaks on something hard.
	"snaps": [
		{"tones": "wood", "many": 6, "shape": "ball", "reach": 0.05, "way": "up", "cone": 0.9, "speed": [0.8, 2.6], "lift": [0.6, 2.0], "falls": 9.8, "springs": 0.3, "life": [0.7, 1.1], "wide": [8, 8], "tone": [-0.4, 1.0], "picture": "shard", "grows": false},
	],
	# The head of something heavy comes down on the ground, and everything round there jumps.
	"slam": [
		{"tones": "sand", "many": 46, "shape": "ring", "reach": 0.3, "low": 0.06, "way": "aside", "speed": [2.6, 4.6], "lift": [0.1, 0.6], "drag": 3.4, "life": [0.5, 0.9], "wide": [5, 11], "tone": [0.0, 1.6], "picture": PUFFS, "wears": true},
		{"tones": "gold", "many": 72, "shape": "ring", "reach": 0.3, "low": 0.02, "way": "aside", "speed": 6.2, "drag": 3.6, "life": [0.25, 0.36], "wide": [4, 1], "tone": [-1.0, 0.8], "darkens": 1.4, "lies": true},
		{"tones": "stone", "many": 16, "shape": "disc", "reach": 0.32, "way": "aside", "speed": [0.6, 2.0], "lift": [2.0, 4.6], "falls": 9.8, "springs": 0.25, "life": [0.8, 1.3], "wide": [4, 3], "tone": [0.0, 1.6], "solid": true},
	],
	# Black powder: a flash, and more smoke than anybody would like.
	"muzzle": [
		{"tones": "fire", "many": 1, "shape": "ball", "way": "up", "speed": 0.0, "life": 0.1, "wide": [11, 7], "tone": -1.0, "picture": "star", "grows": false},
		{"tones": "fire", "many": 26, "shape": "ball", "reach": 0.03, "way": "ahead", "cone": 0.3, "speed": [1.2, 7.5], "drag": 8.0, "life": [0.09, 0.2], "wide": [5, 1], "tone": [-1.0, 0.8], "darkens": 1.6, "quick": 1.2},
		{"tones": "cloud", "many": 20, "shape": "ball", "reach": 0.05, "way": "ahead", "cone": 0.45, "speed": [0.4, 2.8], "lift": [0.1, 0.5], "drag": 2.6, "falls": -0.35, "life": [0.7, 1.5], "wide": [3, 9], "tone": [0.2, 2.0], "picture": PUFFS, "wears": true},
	],
	# Empty cartridges, six of them.
	"cases": [
		{"tones": "gold", "many": 6, "shape": "ball", "reach": 0.03, "way": "ahead", "cone": 0.9, "speed": [0.3, 0.9], "lift": [0.6, 1.5], "falls": 9.8, "life": [0.6, 0.7], "wide": [2, 2], "tone": [0.4, 1.6], "grows": false},
	],
	# A blade that is ready for the strong blow catches the light.
	"glint": [
		{"tones": "gold", "many": 1, "shape": "ball", "way": "up", "speed": 0.0, "life": 0.25, "wide": [6, 14], "tone": -1.0, "picture": "star", "grows": false},
		{"tones": "gold", "many": 10, "shape": "ball", "reach": 0.14, "way": "out", "speed": [0.2, 0.9], "drag": 2.0, "life": [0.25, 0.55], "wide": [2, 1], "tone": [-1.0, 0.6], "grows": false},
	],
}
