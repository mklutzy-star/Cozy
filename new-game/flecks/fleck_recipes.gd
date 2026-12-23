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
}
const ROWS: Array[String] = ["fire", "water", "air", "ice", "lightning", "nature", "earth", "smoke", "steam", "sand", "gold", "petals", "crust", "stone", "iron", "snow", "mud", "glass", "cloud", "soot", "rainbow", "brick", "lit ice", "lit snow", "moss"]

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


const FAR := {"bolt": 1.0, "points to": 1.0, "vine": 1.0, "blast": 5.0, "blizzard": 5.0, "sparks": 8.0, "dust": 6.0, "fire wave": 9.5, "lava bombs": 5.0, "geyser": 6.0}


## Everything there is to play.
static func names() -> Array[String]:
	var all: Array[String] = []
	all.assign(ALL.keys())
	for element: String in ["fire", "water", "air", "ice", "lightning", "nature", "earth"]:
		all.append("gather " + element)
	return all


## The layers of an effect. "rain cloud, water as mud" is the rain cloud with mud for its
## water, so one recipe can do for many things. "hit ice, in the air" is without anything that
## lies on the ground or grows out of it.
static func of(what: String) -> Array:
	var parts := what.split(", ")
	var layers: Array = _gather(parts[0].trim_prefix("gather ")) if parts[0].begins_with("gather ") else ALL.get(parts[0], [])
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


## What rushes into the hand before a spell leaves it, and what it is there, in a third of a
## second. The last is what each element has of its own.
static func _gather(tones: String) -> Array:
	return [
		{"tones": tones, "many": 26, "shape": "ball", "reach": 0.42, "hollow": 0.5, "way": "in", "life": [0.16, 0.34], "wide": [2, 1], "tone": [-0.4, 2.2], "grows": false},
		{"tones": tones, "many": 5, "shape": "ball", "reach": 0.05, "way": "any", "speed": [0.0, 0.1], "at": 0.16, "over": 0.06, "life": [0.12, 0.18], "wide": [2, 2], "tone": [-1.0, 0.0], "grows": false},
		HANDFUL.get(tones, HANDFUL.fire),
	]


const HANDFUL := {
	"fire": {"tones": "fire", "many": 26, "shape": "ball", "reach": 0.08, "way": "up", "speed": [0.5, 1.5], "at": 0.04, "over": 0.24, "life": [0.1, 0.2], "wide": [4, 1], "tone": [0.0, 1.2], "darkens": 2.2, "rim": true, "grows": false},
	"water": {"tones": "water", "many": 14, "shape": "ball", "reach": 0.13, "way": "any", "speed": [0.0, 0.5], "at": 0.04, "over": 0.16, "life": [0.12, 0.22], "wide": [4, 3], "tone": [0.6, 1.9], "picture": "lit", "rim": true, "grows": false},
	"air": {"tones": "air", "many": 5, "shape": "ring", "reach": 0.17, "low": -0.06, "way": "up", "speed": [0.0, 0.7], "whirl": 2.2, "at": 0.02, "over": 0.14, "life": [0.16, 0.28], "wide": [8, 8], "tone": [0.8, 2.0], "picture": "wisp", "rim": true, "grows": false},
	"ice": {"tones": "ice", "many": 6, "shape": "ball", "reach": 0.2, "way": "any", "speed": [0.0, 0.3], "at": 0.04, "over": 0.16, "life": [0.12, 0.2], "wide": [8, 8], "tone": [0.6, 1.8], "picture": ["shard", "snow", "shard"], "rim": true, "grows": false},
	"lightning": {"tones": "lightning", "many": 9, "shape": "ball", "reach": 0.12, "way": "any", "speed": [0.0, 0.4], "at": 0.02, "over": 0.26, "life": [0.06, 0.12], "wide": [5, 9], "tone": [0.0, 2.2], "picture": ["star", "spark"], "rim": true, "grows": false},
	"nature": {"tones": "nature", "many": 9, "shape": "ring", "reach": 0.17, "low": -0.08, "way": "up", "speed": [0.2, 0.8], "whirl": 1.6, "at": 0.0, "over": 0.16, "life": [0.18, 0.28], "wide": [8, 8], "tone": [0.4, 1.8], "picture": "leaf", "grows": false},
	"earth": {"tones": "earth", "many": 13, "shape": "ring", "reach": 0.17, "low": -0.14, "way": "up", "speed": [0.3, 1.1], "whirl": 1.4, "at": 0.0, "over": 0.16, "life": [0.18, 0.28], "wide": [3, 4], "tone": [-0.4, 1.0], "solid": true, "grows": false},
}


const ALL := {
	# --- Fire ---------------------------------------------------------------------------
	# Burns on whatever is under it. As big as usual is a camp fire.
	"fire": [
		{"tones": "fire", "many": 72, "shape": "disc", "reach": 0.26, "way": "up", "speed": [0.9, 2.2], "pinch": 0.9, "drag": 0.6, "life": [0.4, 0.74], "wide": [10, 3], "tone": [0.4, 1.0], "outer": 0.9, "darkens": 2.0, "curl": [0.05, 1.7], "picture": "flame", "rim": true, "goes_on": true},
		{"tones": "fire", "many": 40, "shape": "disc", "reach": 0.16, "way": "up", "speed": [0.6, 1.5], "pinch": 0.6, "life": [0.2, 0.42], "wide": [5, 1], "tone": [-1.0, 0.0], "darkens": 1.4, "goes_on": true},
		{"tones": "fire", "many": 9, "shape": "jets", "jets": 5, "reach": 0.13, "low": 0.2, "way": "up", "speed": [1.9, 2.7], "life": [0.5, 0.75], "wide": [5, 1], "tone": [0.2, 0.7], "darkens": 2.2, "curl": [0.1, 1.3], "tail": 6, "gap": 0.03, "goes_on": true},
		{"tones": "fire", "many": 10, "shape": "disc", "reach": 0.22, "low": 0.5, "way": "up", "speed": [1.3, 2.2], "life": [0.8, 1.4], "wide": [1, 1], "tone": [0.5, 1.5], "darkens": 1.5, "curl": [0.16, 0.9], "goes_on": true},
		{"tones": "soot", "many": 9, "shape": "disc", "reach": 0.1, "low": 1.05, "way": "up", "speed": [0.8, 1.1], "life": [1.1, 1.6], "wide": [3, 8], "tone": [-0.2, 0.8], "curl": [0.14, 0.5], "picture": PUFFS, "wears": true, "goes_on": true},
	],
	"fly fire": [
		# White in the middle, then yellow, orange and red, with dark round it all.
		{"tones": "fire", "many": 26, "shape": "ball", "reach": 0.05, "way": "any", "speed": [0.0, 0.2], "life": [0.08, 0.17], "wide": [4, 2], "tone": [-1.0, 0.0], "goes_on": true},
		{"tones": "fire", "many": 60, "shape": "ball", "reach": 0.13, "way": "any", "speed": [0.0, 0.5], "falls": -2.5, "life": [0.12, 0.26], "wide": [6, 3], "tone": [0.7, 1.5], "darkens": 1.0, "rim": true, "goes_on": true},
		{"tones": "fire", "many": 90, "shape": "ball", "reach": 0.13, "way": "any", "speed": [0.0, 0.8], "falls": -3.0, "life": [0.2, 0.5], "wide": [5, 1], "tone": [1.0, 1.8], "darkens": 1.8, "rim": true, "goes_on": true},
		{"tones": "fire", "many": 16, "shape": "ball", "reach": 0.1, "way": "any", "speed": [0.5, 2.0], "falls": 5.0, "life": [0.3, 0.7], "wide": [1, 1], "tone": [0.0, 1.0], "darkens": 2.0, "goes_on": true},
	],
	"hit fire": [
		{"tones": "fire", "many": 135, "shape": "rays", "rays": 9, "above": 0.3, "reach": 0.75, "low": 0.3, "way": "out", "speed": 0.0, "at": 0.0, "life": 0.08, "wide": [6, 6], "tapers": 0.9, "tone": -1.0, "grows": false},
		{"tones": "fire", "many": 44, "shape": "ball", "reach": 0.12, "low": 0.3, "way": "out", "speed": [0.8, 5.0], "cone": 0.2, "drag": 8.0, "falls": -1.8, "life": [0.16, 0.34], "wide": [6, 1], "tone": [-1.0, -0.2], "darkens": 2.0},
		{"tones": "fire", "many": 58, "shape": "ball", "reach": 0.14, "low": 0.3, "way": "out", "speed": [1.5, 8.5], "cone": 0.2, "drag": 8.0, "falls": -1.8, "life": [0.28, 0.54], "wide": [9, 4], "tone": [0.6, 1.2], "quick": 0.6, "darkens": 2.2, "picture": PUFFS, "rim": true},
		{"tones": "fire", "many": 16, "shape": "ball", "reach": 0.1, "low": 0.3, "way": "out", "speed": [2.5, 5.0], "lift": [0.5, 2.5], "drag": 1.0, "falls": 9.8, "springs": 0.45, "life": [0.4, 0.9], "wide": [2, 1], "tone": [-1.0, 0.0], "darkens": 2.8, "tail": 4, "gap": 0.02},
		{"tones": "soot", "many": 16, "shape": "ball", "reach": 0.3, "low": 0.45, "way": "out", "speed": [0.5, 2.0], "drag": 3.0, "falls": -1.4, "at": 0.16, "over": 0.1, "life": [0.5, 0.9], "wide": [4, 8], "tone": [0.0, 1.0], "darkens": 1.0, "picture": PUFFS, "wears": true},
	],

	# --- Water --------------------------------------------------------------------------
	"fly water": [
		{"tones": "water", "many": 46, "shape": "ball", "reach": 0.13, "way": "any", "speed": [0.0, 0.3], "life": [0.1, 0.2], "wide": [5, 4], "tone": [0.7, 1.9], "picture": "lit", "rim": true, "goes_on": true},
		{"tones": "water", "many": 70, "shape": "ball", "reach": 0.11, "way": "any", "speed": [0.0, 0.8], "falls": 7.0, "life": [0.16, 0.5], "wide": [4, 1], "tone": [0.6, 2.2], "goes_on": true},
		{"tones": "water", "many": 14, "shape": "ball", "reach": 0.14, "way": "any", "speed": [0.2, 1.0], "falls": 7.0, "life": [0.2, 0.6], "wide": [1, 1], "tone": -1.0, "goes_on": true},
	],
	"hit water": [
		# A crown leaps up, falls over outwards,
		{"tones": "water", "many": 176, "shape": "jets", "jets": 11, "reach": 0.24, "way": "aside", "speed": [0.75, 1.9], "lift": [0.5, 4.4], "falls": 9.8, "life": [0.8, 0.95], "wide": [6, 3], "tapers": 0.65, "tone": [1.5, 2.2], "quick": -1.9, "rim": true},
		{"tones": "water", "many": 90, "shape": "ring", "reach": 0.24, "way": "aside", "speed": [0.6, 1.2], "lift": [0.3, 2.6], "falls": 9.8, "life": [0.45, 0.65], "wide": [5, 3], "tone": [1.0, 2.6]},
		# a drop jumps after it,
		{"tones": "water", "many": 40, "shape": "disc", "reach": 0.07, "way": "up", "speed": [0.8, 4.6], "falls": 9.8, "at": 0.24, "life": [0.6, 0.95], "wide": [5, 2], "tone": [0.0, 1.4], "picture": "lit"},
		# and rings run out over the ground.
		{"tones": "water", "many": 60, "shape": "ring", "reach": 0.25, "way": "aside", "speed": 2.6, "drag": 2.0, "life": [0.5, 0.75], "wide": [4, 2], "tone": [-1.0, 0.6], "wears": true, "lies": true},
		{"tones": "water", "many": 50, "shape": "ring", "reach": 0.15, "way": "aside", "speed": 1.7, "drag": 1.6, "at": 0.25, "life": [0.5, 0.8], "wide": [3, 2], "tone": [-1.0, 0.6], "wears": true, "lies": true},
		{"tones": "water", "many": 30, "shape": "disc", "reach": 0.2, "way": "aside", "speed": [0.8, 3.0], "lift": [2.0, 5.0], "falls": 9.8, "springs": 0.25, "life": [0.7, 1.1], "wide": [2, 1], "tone": [-1.0, 1.0]},
	],

	# --- Air ----------------------------------------------------------------------------
	"fly air": [
		# Three lines that wind round each other.
		{"tones": "air", "many": 270, "shape": "ball", "reach": 0.01, "way": "ahead", "speed": 0.02, "life": 0.36, "wide": [4, 1], "tone": 0.2, "darkens": 2.6, "curl": [0.36, 2.3, 3], "even": true, "rim": true, "goes_on": true},
		{"tones": "nature", "many": 7, "shape": "ball", "reach": 0.2, "way": "ahead", "speed": [0.0, 1.0], "life": [0.3, 0.7], "wide": [8, 8], "tone": [1.0, 2.0], "curl": [0.5, 1.6], "picture": "leaf", "goes_on": true},
		{"tones": "sand", "many": 24, "shape": "ball", "reach": 0.3, "way": "any", "speed": [0.0, 0.6], "life": [0.2, 0.6], "wide": [2, 1], "tone": [0.0, 1.5], "goes_on": true},
	],
	"hit air": [
		# Three arms that turn as they open, low over the ground,
		{"tones": "air", "many": 210, "shape": "jets", "jets": 3, "reach": 0.12, "low": 0.1, "way": "aside", "speed": 6.0, "drag": 3.0, "over": 0.34, "even": true, "life": 0.5, "wide": [5, 1], "tone": 0.0, "darkens": 2.8, "whirl": 1.35, "rim": true},
		# and three that wind up out of the middle.
		{"tones": "air", "many": 270, "shape": "jets", "jets": 3, "reach": 0.14, "low": 0.1, "way": "aside", "speed": 1.5, "lift": 3.6, "drag": 1.6, "over": 0.42, "even": true, "life": 0.6, "wide": [4, 1], "tone": 0.0, "darkens": 2.8, "whirl": 1.9, "rim": true},
		{"tones": "sand", "many": 34, "shape": "ring", "reach": 0.3, "low": 0.08, "way": "aside", "speed": [3.0, 6.0], "drag": 3.6, "life": [0.4, 0.8], "wide": [4, 8], "tone": [0.2, 1.4], "whirl": 0.35, "picture": PUFFS, "wears": true},
		{"tones": "nature", "many": 15, "shape": "disc", "reach": 0.5, "low": 0.1, "way": "aside", "speed": [0.6, 2.4], "lift": [2.0, 4.6], "drag": 1.8, "falls": 3.6, "life": [1.0, 1.7], "wide": [8, 8], "tone": [0.6, 2.0], "whirl": 0.5, "picture": "leaf"},
		{"tones": "air", "many": 30, "shape": "ring", "reach": 0.4, "low": 0.1, "way": "aside", "speed": [2.0, 6.0], "lift": [0.4, 2.4], "drag": 2.4, "life": [0.4, 0.9], "wide": [2, 1], "tone": [-0.4, 1.0], "whirl": 0.6},
	],

	# --- Ice ----------------------------------------------------------------------------
	"fly ice": [
		{"tones": "ice", "many": 46, "shape": "ball", "reach": 0.03, "way": "any", "speed": 0.0, "life": 0.15, "wide": [6, 1], "tone": [-0.4, 1.4], "darkens": 1.6, "rim": true, "goes_on": true},
		{"tones": "ice", "many": 14, "shape": "ball", "reach": 0.12, "way": "any", "speed": [0.2, 0.9], "drag": 1.5, "falls": 1.0, "life": [0.35, 0.9], "wide": [8, 8], "tone": [0.0, 1.0], "picture": "snow", "wears": true, "goes_on": true},
		{"tones": "ice", "many": 40, "shape": "ball", "reach": 0.1, "way": "any", "speed": [0.1, 1.1], "drag": 1.5, "falls": 1.4, "life": [0.25, 0.8], "wide": [2, 1], "tone": [0.0, 2.0], "goes_on": true},
	],
	"hit ice": [
		{"tones": "ice", "many": 144, "shape": "rays", "rays": 9, "above": 0.3, "reach": 0.8, "low": 0.3, "way": "out", "speed": 0.0, "at": 0.0, "life": 0.08, "wide": [6, 6], "tapers": 0.9, "tone": -1.0, "grows": false},
		# Frost runs out over the ground, crystals shoot up behind it,
		{"tones": "ice", "many": 230, "shape": "disc", "reach": 1.35, "way": "up", "speed": 0.0, "front": 4.5, "life": [1.5, 2.3], "wide": [5, 5], "tone": [0.8, 3.0], "wears": true, "lies": true},
		{"tones": "ice", "spikes": [12, 0.32, 1.35, 1.05, 7.0], "reach": 0.8, "at": 0.04, "front": 5.0, "life": [1.6, 2.0]},
		# splinters fly, and a cold breath rolls away.
		{"tones": "ice", "many": 18, "shape": "ball", "reach": 0.2, "low": 0.4, "way": "out", "speed": [2.0, 5.0], "lift": [0.5, 2.5], "falls": 9.8, "springs": 0.35, "life": [0.6, 1.1], "wide": [8, 8], "tone": [-0.5, 1.0], "picture": "shard"},
		{"tones": "snow", "many": 26, "shape": "ring", "reach": 0.75, "low": 0.06, "way": "aside", "speed": [1.8, 3.4], "drag": 2.4, "at": 0.1, "life": [0.5, 0.9], "wide": [4, 8], "tone": [0.8, 2.2], "picture": PUFFS, "wears": true},
		{"tones": "ice", "many": 16, "shape": "disc", "reach": 1.0, "low": 0.5, "tall": 0.9, "way": "down", "speed": [0.1, 0.3], "drag": 0.5, "at": 0.3, "over": 0.4, "life": [0.7, 1.2], "wide": [8, 8], "tone": [0.0, 1.0], "curl": [0.1, 0.6], "picture": "snow", "wears": true},
	],

	# --- Lightning ----------------------------------------------------------------------
	# From one place to another, at once.
	"bolt": [
		{"tones": "lightning", "many": 260, "bolt": [0.42, 8.0, 3], "life": 0.42, "wide": [2, 1], "tone": -1.0, "grows": false},
		{"tones": "lightning", "many": 260, "bolt": [0.42, 8.0, 3], "life": 0.36, "wide": [5, 2], "tone": [1.6, 2.0], "darkens": 1.0, "grows": false},
	],
	"hit lightning": [
		{"tones": "lightning", "many": 242, "shape": "rays", "rays": 11, "above": 0.4, "reach": 1.1, "low": 0.15, "way": "out", "speed": 0.0, "at": 0.0, "life": 0.08, "wide": [7, 7], "tapers": 0.9, "tone": -1.0, "grows": false},
		{"tones": "lightning", "many": 1, "low": 0.2, "life": 0.16, "wide": [14, 18], "tone": 0.0, "darkens": 2.0, "picture": "puff", "grows": false},
		{"tones": "lightning", "many": 30, "shape": "ball", "reach": 0.08, "low": 0.15, "way": "out", "speed": [1.5, 5.0], "lift": [0.5, 3.5], "drag": 0.8, "falls": 9.8, "springs": 0.5, "life": [0.4, 1.0], "wide": [2, 1], "tone": [-1.0, 0.0], "darkens": 2.6, "tail": 4, "gap": 0.018},
		{"tones": "lightning", "many": 200, "crawl": [1.0, 7.0, 6, 0.8], "life": 0.55, "wide": [2, 1], "tone": -1.0},
		{"tones": "lightning", "many": 200, "crawl": [1.0, 7.0, 6, 0.8], "life": 0.5, "wide": [4, 2], "tone": [1.8, 2.2]},
		{"tones": "soot", "many": 26, "shape": "disc", "reach": 0.3, "way": "up", "speed": 0.0, "at": 0.08, "life": [1.4, 2.0], "wide": [4, 3], "tone": [1.8, 3.0], "wears": true, "lies": true},
		{"tones": "soot", "many": 7, "shape": "disc", "reach": 0.12, "low": 0.1, "way": "up", "speed": [0.5, 1.0], "at": 0.2, "over": 0.3, "life": [0.6, 1.0], "wide": [3, 7], "tone": [-0.4, 0.6], "picture": PUFFS, "wears": true},
	],

	# --- Nature -------------------------------------------------------------------------
	"fly nature": [
		{"tones": "nature", "many": 44, "shape": "ball", "reach": 0.11, "way": "any", "speed": [0.0, 0.3], "life": [0.1, 0.22], "wide": [5, 3], "tone": [-0.2, 1.8], "picture": "lit", "rim": true, "goes_on": true},
		{"tones": "nature", "many": 60, "shape": "ball", "reach": 0.12, "way": "any", "speed": [0.0, 0.6], "falls": 0.8, "life": [0.25, 0.75], "wide": [3, 1], "tone": [0.4, 1.6], "darkens": 1.6, "curl": [0.12, 1.2], "rim": true, "goes_on": true},
		{"tones": "nature", "many": 10, "shape": "ball", "reach": 0.14, "way": "any", "speed": [0.0, 0.6], "falls": 1.0, "life": [0.5, 1.0], "wide": [8, 8], "tone": [0.4, 1.6], "curl": [0.18, 0.9], "picture": "leaf", "goes_on": true},
		{"tones": "petals", "many": 12, "shape": "ball", "reach": 0.14, "way": "any", "speed": [0.0, 0.6], "falls": 0.8, "life": [0.5, 1.1], "wide": [8, 8], "tone": [0.0, 3.0], "curl": [0.2, 0.8], "picture": "petal", "goes_on": true},
	],
	"hit nature": [
		{"tones": "nature", "many": 90, "shape": "disc", "reach": 1.2, "way": "up", "speed": 0.0, "front": 3.4, "life": [0.5, 1.2], "wide": [4, 2], "tone": [-0.6, 1.4], "darkens": 1.4, "wears": true, "lies": true},
		{"tones": "nature", "spikes": [15, 0.22, 0.75, 1.1, 2.4], "reach": 1.0, "at": 0.05, "front": 3.4, "life": [1.5, 2.1]},
		{"tones": "petals", "many": 15, "shape": "disc", "reach": 1.0, "low": 0.35, "tall": 0.35, "way": "up", "speed": 0.0, "front": 2.6, "at": 0.16, "life": [1.3, 1.9], "wide": [8, 8], "tone": [0.0, 3.0], "picture": "flower"},
		{"tones": "nature", "many": 24, "shape": "disc", "reach": 0.7, "low": 0.1, "way": "aside", "speed": [0.3, 1.6], "lift": [2.0, 4.4], "drag": 1.6, "falls": 3.4, "front": 5.0, "life": [1.0, 1.8], "wide": [8, 8], "tone": [0.2, 1.8], "curl": [0.22, 0.8], "picture": "leaf"},
		{"tones": "petals", "many": 18, "shape": "disc", "reach": 0.8, "low": 0.2, "way": "aside", "speed": [0.2, 1.2], "lift": [1.5, 3.4], "drag": 1.8, "falls": 2.4, "at": 0.1, "life": [1.1, 1.9], "wide": [8, 8], "tone": [0.0, 3.0], "curl": [0.22, 0.7], "picture": "petal"},
		{"tones": "gold", "many": 34, "shape": "disc", "reach": 1.0, "way": "up", "speed": [0.6, 1.9], "drag": 0.8, "front": 5.0, "life": [0.6, 1.3], "wide": [1, 1], "tone": [-0.5, 1.0], "curl": [0.1, 0.8]},
	],

	# --- Earth --------------------------------------------------------------------------
	# It runs along through the ground.
	"fly earth": [
		{"tones": "earth", "many": 46, "shape": "disc", "reach": 0.24, "low": -0.05, "way": "up", "lift": [1.2, 3.4], "falls": 9.8, "life": [0.5, 0.75], "wide": [5, 4], "tone": [0.0, 1.4], "solid": true, "goes_on": true},
		{"tones": "sand", "many": 40, "shape": "disc", "reach": 0.25, "low": 0.05, "way": "any", "speed": [0.2, 1.0], "falls": -0.6, "life": [0.35, 0.9], "wide": [3, 7], "tone": [0.4, 1.6], "picture": PUFFS, "wears": true, "goes_on": true},
		{"tones": "earth", "many": 40, "shape": "disc", "reach": 0.16, "way": "up", "speed": 0.0, "life": 1.2, "wide": [5, 4], "tone": [1.6, 3.0], "wears": true, "lies": true, "goes_on": true},
	],
	"hit earth": [
		{"tones": "earth", "many": 54, "shape": "disc", "reach": 0.7, "low": -0.05, "way": "aside", "speed": [0.2, 1.8], "lift": [1.6, 6.2], "falls": 9.8, "springs": 0.28, "front": 9.0, "life": [1.3, 2.1], "wide": [6, 5], "tone": [0.0, 1.4], "solid": true},
		{"tones": "stone", "many": 12, "shape": "disc", "reach": 0.5, "way": "aside", "speed": [0.4, 2.0], "lift": [3.0, 6.0], "falls": 9.8, "springs": 0.3, "life": [1.4, 2.1], "wide": [4, 3], "tone": [0.0, 1.0], "solid": true},
		{"tones": "sand", "many": 80, "shape": "ring", "reach": 0.4, "low": 0.1, "way": "aside", "speed": [3.0, 7.0], "drag": 4.0, "falls": -0.4, "life": [0.6, 1.3], "wide": [6, 11], "tone": [0.4, 1.4], "picture": PUFFS, "wears": true},
		{"tones": "sand", "many": 30, "shape": "disc", "reach": 0.45, "low": 0.1, "way": "up", "speed": [1.0, 4.5], "drag": 3.4, "life": [0.6, 1.2], "wide": [4, 8], "tone": [0.4, 1.6], "picture": PUFFS, "wears": true},
		{"tones": "earth", "many": 50, "shape": "disc", "reach": 0.5, "way": "aside", "speed": [0.5, 3.0], "lift": [2.0, 6.5], "falls": 9.8, "springs": 0.2, "life": [0.9, 1.6], "wide": [2, 1], "tone": [-0.5, 1.5]},
	],

	# --- Two together -------------------------------------------------------------------
	"steam": [
		{"tones": "steam", "many": 70, "shape": "disc", "reach": 0.6, "low": 0.1, "way": "up", "speed": [0.5, 1.3], "drag": 0.5, "life": [1.2, 2.0], "wide": [5, 9], "tone": [-0.3, 1.0], "outer": 0.8, "curl": [0.16, 0.45], "picture": PUFFS, "rim": true, "wears": true, "goes_on": true},
	],
	"rain cloud": [
		{"tones": "cloud", "many": 80, "shape": "ball", "reach": 1.05, "flat": 0.34, "low": 3.0, "way": "any", "speed": [0.0, 0.12], "life": [1.6, 2.8], "wide": [9, 13], "tone": [0.6, 1.8], "picture": PUFFS, "rim": true, "wears": true, "goes_on": true},
		{"tones": "water", "many": 90, "shape": "disc", "reach": 0.95, "low": 2.8, "way": "down", "speed": [8.0, 9.5], "life": 0.32, "wide": [8, 8], "tone": [-0.2, 1.6], "picture": "rain", "goes_on": true},
		{"tones": "water", "many": 40, "shape": "disc", "reach": 1.0, "way": "aside", "speed": [0.2, 0.7], "lift": [0.8, 1.7], "falls": 9.8, "life": [0.2, 0.34], "wide": [2, 1], "tone": [-1.0, 0.8], "goes_on": true},
	],
	"storm cloud": [
		{"tones": "smoke", "many": 110, "shape": "ball", "reach": 1.35, "flat": 0.32, "low": 3.2, "way": "any", "speed": [0.0, 0.2], "life": [1.3, 2.4], "wide": [9, 14], "tone": [1.2, 2.6], "whirl": 0.07, "picture": PUFFS, "rim": true, "wears": true, "goes_on": true},
		# It flickers inside,
		{"tones": "lightning", "many": 5, "shape": "ball", "reach": 0.9, "flat": 0.2, "low": 3.0, "way": "any", "speed": [0.0, 0.1], "life": [0.4, 0.9], "wide": [9, 0], "tone": [1.0, 2.0], "darkens": 5.0, "picture": "puff", "goes_on": true},
		# and rags of it hang down.
		{"tones": "smoke", "many": 26, "shape": "disc", "reach": 1.1, "low": 2.9, "way": "down", "speed": [0.3, 0.8], "life": [0.5, 1.1], "wide": [5, 1], "tone": [1.4, 3.0], "goes_on": true},
	],
	"snow cloud": [
		{"tones": "snow", "many": 60, "shape": "ball", "reach": 1.3, "flat": 0.26, "low": 3.1, "way": "any", "speed": [0.0, 0.12], "life": [1.6, 2.8], "wide": [8, 13], "tone": [0.8, 2.4], "picture": PUFFS, "rim": true, "wears": true, "goes_on": true},
		{"tones": "snow", "many": 46, "shape": "disc", "reach": 1.45, "low": 2.95, "way": "down", "speed": [0.95, 1.3], "life": [2.2, 2.9], "wide": [8, 8], "tone": [-0.4, 1.2], "curl": [0.2, 0.5], "picture": "snow", "goes_on": true},
		{"tones": "snow", "many": 110, "shape": "disc", "reach": 1.5, "low": 2.95, "way": "down", "speed": [0.9, 1.6], "life": [1.8, 2.9], "wide": [2, 1], "tone": [-0.4, 1.4], "curl": [0.16, 0.6], "goes_on": true},
	],
	"sandstorm": [
		{"tones": "sand", "many": 300, "shape": "disc", "reach": 0.32, "hollow": 0.7, "low": 0.06, "tall": 2.2, "way": "up", "speed": [0.2, 0.7], "life": [0.5, 1.0], "wide": [10, 6], "tone": [0.9, 1.7], "bands": [2, 5.0], "whirl": 1.15, "widens": 1.15, "picture": PUFFS, "rim": true, "goes_on": true},
		{"tones": "sand", "many": 60, "shape": "disc", "reach": 0.42, "low": 0.1, "tall": 2.0, "way": "up", "speed": [0.1, 0.5], "life": [0.6, 1.2], "wide": [2, 1], "tone": [-0.6, 1.0], "whirl": 0.9, "widens": 1.5, "goes_on": true},
		{"tones": "sand", "many": 44, "shape": "ring", "reach": 0.5, "low": 0.08, "way": "aside", "speed": [0.6, 1.8], "drag": 1.5, "life": [0.6, 1.2], "wide": [5, 11], "tone": [0.4, 1.6], "whirl": 0.5, "picture": PUFFS, "wears": true, "goes_on": true},
		{"tones": "earth", "many": 14, "shape": "disc", "reach": 0.4, "low": 0.2, "tall": 1.2, "way": "up", "speed": [0.2, 0.6], "life": [1.0, 1.8], "wide": [2, 2], "tone": [0.0, 1.0], "whirl": 1.0, "widens": 0.9, "solid": true, "goes_on": true},
	],
	"pollen": [
		{"tones": "gold", "many": 130, "shape": "ball", "reach": 0.75, "flat": 0.6, "low": 0.95, "way": "any", "speed": [0.05, 0.3], "life": [1.4, 2.6], "wide": [2, 1], "tone": [-0.6, 1.6], "curl": [0.22, 0.35], "goes_on": true},
		{"tones": "gold", "many": 14, "shape": "ball", "reach": 0.7, "flat": 0.6, "low": 0.95, "way": "any", "speed": [0.05, 0.25], "life": [0.8, 1.4], "wide": [8, 8], "tone": [0.0, 1.0], "curl": [0.2, 0.4], "picture": "spark", "goes_on": true},
	],
	"live water": [
		{"tones": "lightning", "many": 200, "crawl": [1.15, 7.0, 4, 1.3], "life": 1.0, "wide": [2, 2], "tone": -1.0, "goes_on": true},
		{"tones": "lightning", "many": 200, "crawl": [1.15, 7.0, 4, 1.3], "life": 1.0, "wide": [4, 4], "tone": [1.7, 2.3], "goes_on": true},
		{"tones": "lightning", "many": 26, "shape": "disc", "reach": 1.0, "low": 0.05, "way": "aside", "speed": [0.2, 1.0], "lift": [1.0, 3.2], "falls": 9.8, "life": [0.25, 0.6], "wide": [2, 1], "tone": [-1.0, 0.5], "darkens": 2.4, "tail": 3, "gap": 0.02, "goes_on": true},
	],
	"lava": [
		{"tones": "crust", "many": 190, "shape": "disc", "reach": 1.05, "way": "up", "speed": 0.0, "life": [0.8, 2.4], "wide": [6, 5], "tone": [-0.8, 0.7], "outer": 2.6, "darkens": 0.8, "lies": true, "goes_on": true},
		{"tones": "fire", "many": 60, "shape": "disc", "reach": 0.7, "low": 0.01, "way": "up", "speed": 0.0, "life": [0.4, 1.1], "wide": [3, 1], "tone": [-0.8, 0.8], "lies": true, "goes_on": true},
		# Bubbles that swell and burst, small flames, and sparks.
		{"tones": "fire", "many": 9, "shape": "disc", "reach": 0.65, "low": 0.03, "way": "up", "speed": 0.12, "life": [0.4, 0.8], "wide": [3, 8], "tone": [0.4, 1.4], "picture": "bubble", "goes_on": true},
		{"tones": "fire", "many": 44, "shape": "disc", "reach": 0.8, "way": "up", "speed": [0.5, 1.1], "life": [0.25, 0.5], "wide": [4, 1], "tone": [0.0, 1.0], "darkens": 2.4, "goes_on": true},
		{"tones": "fire", "many": 14, "shape": "disc", "reach": 0.7, "way": "aside", "speed": [0.1, 0.8], "lift": [1.4, 3.0], "falls": 7.0, "life": [0.5, 0.9], "wide": [2, 1], "tone": [-0.6, 0.6], "darkens": 2.4, "goes_on": true},
	],
	"lava erupts": [
		{"tones": "fire", "many": 120, "shape": "disc", "reach": 0.16, "way": "up", "speed": [2.0, 6.5], "cone": 0.16, "falls": 9.8, "over": 0.35, "life": [0.7, 1.3], "wide": [8, 4], "tone": [0.4, 1.2], "darkens": 2.0, "picture": ["lump", "puff"], "rim": true},
		{"tones": "crust", "many": 20, "shape": "disc", "reach": 0.16, "way": "up", "speed": [3.0, 6.0], "cone": 0.25, "falls": 9.8, "springs": 0.15, "over": 0.3, "life": [1.2, 2.0], "wide": [5, 4], "tone": [-0.6, 0.6], "darkens": 2.4, "solid": true},
		{"tones": "soot", "many": 26, "shape": "disc", "reach": 0.2, "low": 0.5, "way": "up", "speed": [1.0, 3.0], "drag": 1.4, "at": 0.1, "over": 0.4, "life": [0.8, 1.5], "wide": [5, 12], "tone": [0.8, 2.0], "darkens": -1.0, "picture": PUFFS, "wears": true},
	],
	# It rolls on for eight metres. What is ahead begins later.
	"fire wave": [
		{"tones": "fire", "many": 260, "shape": "line", "reach": 0.85, "long": 8.0, "front": 9.0, "way": "up", "speed": [0.8, 3.6], "drag": 2.4, "life": [0.2, 0.42], "wide": [6, 1], "tone": [-1.0, 0.2], "darkens": 2.4, "curl": [0.08, 1.4]},
		{"tones": "fire", "many": 300, "shape": "line", "reach": 0.95, "long": 8.0, "front": 9.0, "way": "up", "speed": [1.4, 5.2], "drag": 2.4, "life": [0.3, 0.62], "wide": [11, 3], "tone": [0.7, 1.3], "darkens": 2.4, "curl": [0.08, 1.4], "picture": ["flame", "flame", "puff"], "rim": true},
		{"tones": "fire", "many": 200, "shape": "line", "reach": 0.95, "long": 8.0, "front": 9.0, "at": 0.3, "over": 0.5, "way": "up", "speed": [0.6, 1.6], "life": [0.3, 0.7], "wide": [4, 1], "tone": [0.0, 1.0], "darkens": 2.6},
		{"tones": "fire", "many": 60, "shape": "line", "reach": 0.9, "long": 8.0, "front": 9.0, "at": 0.1, "way": "up", "speed": [1.8, 4.0], "drag": 0.6, "life": [0.6, 1.2], "wide": [2, 1], "tone": [-0.4, 1.0], "darkens": 2.2, "curl": [0.2, 0.9]},
		{"tones": "soot", "many": 110, "shape": "line", "reach": 0.9, "long": 8.0, "front": 9.0, "at": 0.34, "low": 0.5, "tall": 0.6, "way": "up", "speed": [0.8, 1.8], "life": [0.6, 1.2], "wide": [4, 11], "tone": [0.8, 1.8], "darkens": -0.6, "picture": PUFFS, "wears": true},
	],
	"ice sheet": [
		{"tones": "ice", "many": 330, "shape": "disc", "reach": 1.7, "way": "up", "speed": 0.0, "front": 4.5, "life": [1.6, 2.4], "wide": [5, 5], "tone": [0.8, 3.0], "wears": true, "lies": true},
		{"tones": "ice", "spikes": [16, 0.08, 0.2, 1.2, 3.0], "reach": 1.6, "front": 4.5, "life": [0.5, 0.9]},
		{"tones": "snow", "many": 40, "shape": "ring", "reach": 0.3, "low": 0.1, "way": "aside", "speed": [2.5, 5.0], "drag": 2.2, "falls": -0.2, "life": [0.6, 1.1], "wide": [5, 10], "tone": [0.6, 1.8], "picture": PUFFS, "wears": true},
	],
	"meltwater": [
		{"tones": "water", "many": 120, "shape": "ball", "reach": 0.5, "low": 0.55, "way": "out", "speed": [0.6, 2.4], "falls": 9.8, "springs": 0.15, "over": 0.35, "life": [0.6, 1.1], "wide": [5, 2], "tone": [0.0, 1.8], "picture": "lit", "rim": true},
		{"tones": "water", "many": 140, "shape": "ring", "reach": 0.3, "way": "aside", "speed": [1.4, 2.4], "drag": 1.4, "over": 0.5, "life": [0.7, 1.2], "wide": [4, 2], "tone": [-0.6, 1.6], "wears": true, "lies": true},
		{"tones": "steam", "many": 34, "shape": "disc", "reach": 0.5, "low": 0.3, "way": "up", "speed": [0.8, 1.8], "drag": 0.8, "over": 0.4, "life": [0.8, 1.5], "wide": [5, 11], "tone": [0.0, 1.2], "picture": PUFFS, "wears": true},
	],
	"mud": [
		{"tones": "mud", "many": 132, "shape": "jets", "jets": 11, "reach": 0.2, "way": "aside", "speed": [0.8, 2.4], "lift": [0.4, 3.2], "falls": 9.8, "life": [0.5, 0.7], "wide": [6, 3], "tapers": 0.6, "tone": [0.6, 1.6], "quick": -1.0, "rim": true},
		{"tones": "mud", "many": 26, "shape": "disc", "reach": 0.3, "way": "aside", "speed": [0.6, 2.6], "lift": [1.5, 4.0], "falls": 9.8, "life": [0.9, 1.5], "wide": [4, 4], "tone": [-0.4, 1.4], "picture": "lit"},
		{"tones": "mud", "many": 200, "shape": "disc", "reach": 1.2, "way": "up", "speed": 0.0, "front": 4.0, "life": [1.6, 2.4], "wide": [6, 5], "tone": [0.0, 2.4], "wears": true, "lies": true},
	],
	"grows": [
		# Two lines wind up round what grows, with leaves in them.
		{"tones": "nature", "many": 220, "shape": "jets", "jets": 2, "reach": 0.5, "way": "up", "speed": 3.4, "over": 0.9, "even": true, "life": 0.62, "wide": [4, 1], "tone": -0.4, "darkens": 2.4, "whirl": 1.1},
		{"tones": "nature", "many": 26, "shape": "disc", "reach": 0.6, "hollow": 0.6, "way": "up", "speed": [1.2, 3.2], "drag": 0.6, "over": 0.9, "life": [0.8, 1.4], "wide": [8, 8], "tone": [0.2, 1.8], "whirl": 0.7, "picture": "leaf"},
		{"tones": "gold", "many": 40, "shape": "disc", "reach": 0.6, "way": "up", "speed": [0.8, 3.4], "over": 0.9, "life": [0.6, 1.2], "wide": [1, 1], "tone": [-0.6, 1.0], "whirl": 0.5},
		{"tones": "earth", "many": 24, "shape": "disc", "reach": 0.3, "way": "aside", "speed": [0.4, 1.6], "lift": [1.4, 3.2], "falls": 9.8, "springs": 0.2, "over": 0.2, "life": [0.7, 1.3], "wide": [3, 2], "tone": [0.0, 1.2], "solid": true},
	],
	"spores": [
		{"tones": "gold", "many": 70, "shape": "ball", "reach": 0.35, "low": 0.6, "way": "out", "speed": [0.4, 2.2], "drag": 2.6, "falls": -0.15, "life": [0.9, 1.9], "wide": [2, 1], "tone": [-0.6, 1.4], "curl": [0.14, 0.5]},
		{"tones": "sand", "many": 24, "shape": "ball", "reach": 0.3, "low": 0.6, "way": "out", "speed": [0.6, 2.0], "drag": 3.0, "life": [0.5, 0.9], "wide": [4, 10], "tone": [-0.2, 0.8], "picture": PUFFS, "wears": true},
	],
	"door leaves": [
		# A few come off when a door of them opens, and flutter down.
		{"tones": "nature", "many": 13, "shape": "disc", "reach": 0.55, "flat": 0.3, "low": 0.5, "tall": 1.6, "way": "aside", "speed": [0.1, 0.5], "lift": [0.0, 0.5], "drag": 1.6, "falls": 1.7, "over": 0.35, "life": [0.9, 1.6], "wide": [6, 8], "tone": [1.4, 3.4], "curl": [0.16, 0.8], "picture": "leaf"},
		{"tones": "petals", "many": 7, "shape": "disc", "reach": 0.6, "flat": 0.3, "low": 1.0, "tall": 1.2, "way": "aside", "speed": [0.1, 0.4], "lift": [0.0, 0.4], "drag": 1.6, "falls": 1.2, "over": 0.4, "life": [1.0, 1.8], "wide": [6, 8], "tone": [0.6, 3.0], "curl": [0.2, 0.7], "picture": "petal"},
	],
	"leaves": [
		{"tones": "nature", "many": 60, "shape": "wall", "reach": 1.0, "tall": 1.5, "way": "ahead", "speed": [0.2, 1.2], "cone": 0.8, "lift": [0.4, 1.8], "drag": 1.4, "falls": 3.0, "over": 0.5, "life": [0.9, 1.7], "wide": [8, 8], "tone": [0.0, 2.0], "curl": [0.16, 0.8], "picture": "leaf"},
		{"tones": "nature", "many": 120, "shape": "wall", "reach": 1.05, "tall": 1.6, "way": "up", "speed": 0.0, "over": 0.5, "life": [0.3, 0.8], "wide": [4, 1], "tone": [-0.6, 1.6]},
	],
	"frost": [
		{"tones": "snow", "many": 40, "shape": "disc", "reach": 0.8, "low": 0.1, "way": "up", "speed": [0.2, 0.9], "drag": 1.2, "front": 4.0, "life": [0.6, 1.2], "wide": [5, 11], "tone": [0.4, 1.8], "picture": PUFFS, "wears": true},
		{"tones": "ice", "many": 30, "shape": "disc", "reach": 1.1, "low": 0.2, "tall": 0.9, "way": "down", "speed": [0.1, 0.4], "front": 4.0, "life": [0.7, 1.5], "wide": [8, 8], "tone": [-0.6, 0.8], "curl": [0.1, 0.6], "picture": "snow", "wears": true},
		{"tones": "ice", "many": 60, "shape": "disc", "reach": 1.1, "low": 0.05, "tall": 0.9, "way": "up", "speed": [0.0, 0.3], "front": 4.0, "life": [0.3, 0.9], "wide": [2, 1], "tone": [-1.0, 0.6]},
	],
	"magnet": [
		# Filings lie along the lines that a magnet has, and light runs down them.
		{"tones": "iron", "many": 260, "field": [1.45, 10, 1, 0.0, 1.5], "life": [0.5, 1.1], "wide": [2, 2], "tone": [-0.8, 1.6], "goes_on": true},
		{"tones": "lightning", "many": 330, "field": [1.45, 10, 2, 0.45, 1.5], "life": 1.0, "wide": [3, 3], "tapers": 0.6, "tone": -0.3, "quick": 3.4, "goes_on": true},
		{"tones": "iron", "many": 34, "shape": "ball", "reach": 1.5, "hollow": 0.8, "low": 0.1, "way": "in", "life": [0.35, 0.7], "wide": [3, 2], "tone": [-0.6, 1.0], "curl": [0.16, 1.2], "goes_on": true},
	],
	"nail storm": [
		# Everything that is iron, down to the nails, goes round a stone.
		{"tones": "iron", "many": 46, "shape": "ring", "reach": 1.7, "low": 0.2, "tall": 1.35, "way": "up", "speed": 0.0, "life": 1.0, "wide": [8, 8], "tone": [-0.8, 0.8], "whirl": 0.6, "picture": ["shard", "shard", "chip"], "goes_on": true},
		{"tones": "iron", "many": 34, "shape": "ring", "reach": 1.42, "low": 0.3, "tall": 1.3, "way": "up", "speed": 0.0, "life": 1.0, "wide": [5, 5], "tone": [-0.8, 0.6], "whirl": 0.86, "picture": ["shard", "chip"], "goes_on": true},
		# The air that goes with them, in streaks,
		{"tones": "air", "many": 420, "shape": "comets", "comets": 10, "arc": 1.5, "reach": 1.75, "low": 0.12, "tall": 1.5, "way": "up", "speed": 0.0, "life": 1.0, "wide": [3, 3], "tapers": 0.8, "tone": -0.6, "quick": 3.6, "whirl": 0.72, "goes_on": true},
		{"tones": "iron", "many": 300, "shape": "comets", "comets": 8, "arc": 1.2, "reach": 1.58, "low": 0.25, "tall": 1.3, "way": "up", "speed": 0.0, "life": 1.0, "wide": [4, 4], "tapers": 0.8, "tone": -1.0, "quick": 3.0, "whirl": 1.0, "goes_on": true},
		# where they strike each other, and the dust under it.
		{"tones": "lightning", "many": 30, "shape": "ring", "reach": 1.65, "low": 0.3, "tall": 1.2, "way": "any", "speed": [0.3, 1.6], "life": [0.12, 0.3], "wide": [3, 1], "tone": [-1.0, 0.6], "goes_on": true},
		{"tones": "sand", "many": 40, "shape": "ring", "reach": 1.7, "low": 0.06, "way": "aside", "speed": [0.3, 1.2], "drag": 1.4, "life": [0.5, 1.0], "wide": [4, 9], "tone": [0.6, 1.8], "whirl": 0.3, "picture": PUFFS, "wears": true, "goes_on": true},
	],
	"repels": [
		# The same lines, but the light runs the other way, and all that is iron flies outwards.
		{"tones": "iron", "many": 260, "field": [1.45, 10, 1, 0.0, 1.5], "life": [0.4, 0.8], "wide": [2, 2], "tone": [-0.8, 1.6], "goes_on": true},
		{"tones": "lightning", "many": 330, "field": [1.45, 10, 2, -0.8, 1.5], "life": 1.0, "wide": [3, 3], "tapers": 0.6, "tone": -0.3, "quick": 3.4, "goes_on": true},
		{"tones": "iron", "many": 60, "shape": "ball", "reach": 0.6, "flat": 0.6, "low": 0.15, "way": "out", "speed": [2.0, 3.6], "drag": 1.0, "life": [0.5, 0.9], "wide": [3, 2], "tone": [-0.6, 1.0], "goes_on": true},
		{"tones": "lightning", "many": 256, "shape": "ring", "reach": 0.7, "low": -0.2, "way": "aside", "speed": 2.4, "drag": 0.6, "life": 1.3, "groups": 2, "wide": [3, 2], "tone": [-0.2, 0.6], "darkens": 2.4, "goes_on": true},
	],
	"hovers": [
		# Cold air is heavy: it pours off the stone and runs out over the ground.
		{"tones": "steam", "many": 54, "shape": "disc", "reach": 0.62, "low": -0.02, "way": "down", "speed": [0.3, 0.8], "life": [0.7, 1.3], "wide": [4, 11], "tone": [0.4, 1.8], "picture": PUFFS, "wears": true, "goes_on": true},
		{"tones": "steam", "many": 40, "shape": "ring", "reach": 0.5, "low": -0.42, "way": "aside", "speed": [0.3, 0.9], "drag": 0.7, "life": [0.8, 1.5], "wide": [5, 12], "tone": [0.8, 2.2], "picture": PUFFS, "wears": true, "goes_on": true},
		{"tones": "ice", "many": 132, "shape": "ring", "reach": 0.6, "low": -0.45, "way": "up", "speed": 0.62, "life": 0.75, "wide": [2, 2], "tone": 0.4, "darkens": 1.8, "groups": 3, "goes_on": true},
		{"tones": "lightning", "many": 14, "shape": "disc", "reach": 0.5, "low": -0.4, "way": "up", "speed": [0.4, 1.0], "life": [0.3, 0.6], "wide": [2, 1], "tone": [-0.6, 1.6], "goes_on": true},
	],
	"floats": [
		# Rings of cold light that rise under it, one after the other.
		{"tones": "ice", "many": 132, "shape": "ring", "reach": 0.62, "way": "up", "speed": 0.8, "pinch": 0.4, "life": 1.0, "wide": [2, 2], "tone": 0.6, "darkens": 1.6, "groups": 3, "goes_on": true},
		{"tones": "lightning", "many": 16, "shape": "disc", "reach": 0.5, "low": 0.1, "way": "up", "speed": [0.5, 1.4], "life": [0.4, 0.9], "wide": [2, 1], "tone": [-0.6, 1.6], "goes_on": true},
		{"tones": "ice", "many": 9, "shape": "disc", "reach": 0.55, "low": 0.1, "way": "up", "speed": [0.3, 0.9], "life": [0.6, 1.2], "wide": [8, 8], "tone": [-0.4, 0.8], "picture": "snow", "goes_on": true},
	],
	"splits": [
		{"tones": "ice", "spikes": [9, 0.3, 0.8, 1.2, 4.0], "reach": 0.35, "front": 6.0, "life": [0.9, 1.3]},
		{"tones": "stone", "many": 34, "shape": "wall", "reach": 0.3, "low": 0.1, "tall": 1.1, "way": "any", "speed": [0.8, 2.6], "lift": [0.4, 2.4], "falls": 9.8, "springs": 0.25, "at": 0.08, "life": [1.2, 1.9], "wide": [5, 4], "tone": [-0.4, 1.2], "solid": true},
		{"tones": "ice", "many": 20, "shape": "wall", "reach": 0.25, "low": 0.1, "tall": 1.0, "way": "any", "speed": [1.2, 3.4], "lift": [0.5, 2.0], "falls": 9.8, "springs": 0.3, "at": 0.08, "life": [0.6, 1.1], "wide": [8, 8], "tone": [-0.6, 0.8], "picture": "shard"},
		{"tones": "stone", "many": 36, "shape": "wall", "reach": 0.4, "low": 0.1, "tall": 0.9, "way": "any", "speed": [0.6, 2.2], "drag": 3.0, "at": 0.08, "life": [0.6, 1.2], "wide": [5, 12], "tone": [-1.0, 0.0], "picture": PUFFS, "wears": true},
	],

	# --- What a leftover does when the next element comes ----------------------------------
	"lava bombs": [
		{"tones": "fire", "many": 260, "shape": "rays", "rays": 11, "above": 0.4, "reach": 1.9, "low": 0.1, "way": "out", "speed": 0.0, "life": 0.08, "wide": [8, 8], "tapers": 0.9, "tone": -1.0, "grows": false},
		{"tones": "fire", "many": 80, "shape": "ball", "reach": 0.3, "flat": 0.4, "low": 0.25, "way": "out", "speed": [0.5, 5.0], "cone": 0.3, "lift": [0.0, 3.0], "drag": 6.0, "falls": -1.0, "life": [0.2, 0.42], "wide": [7, 2], "tone": [-1.0, -0.2], "darkens": 2.0},
		{"tones": "fire", "many": 100, "shape": "ball", "reach": 0.45, "flat": 0.4, "low": 0.25, "way": "out", "speed": [1.5, 8.0], "cone": 0.3, "lift": [0.0, 3.0], "drag": 6.0, "falls": -1.0, "life": [0.34, 0.68], "wide": [13, 5], "tone": [0.6, 1.2], "quick": 0.6, "darkens": 2.4, "picture": PUFFS, "rim": true},
		{"tones": "fire", "many": 40, "shape": "disc", "reach": 0.5, "low": 0.1, "way": "aside", "speed": [1.0, 4.0], "lift": [2.0, 6.5], "drag": 0.8, "falls": 9.8, "springs": 0.4, "life": [0.6, 1.3], "wide": [2, 1], "tone": [-1.0, 0.0], "darkens": 2.8, "tail": 3, "gap": 0.02},
		{"tones": "soot", "many": 60, "shape": "disc", "reach": 0.5, "low": 0.3, "way": "out", "speed": [0.5, 3.5], "lift": [0.5, 2.0], "drag": 3.0, "falls": -1.0, "at": 0.12, "over": 0.2, "life": [0.8, 1.5], "wide": [6, 13], "tone": [1.2, 2.4], "darkens": -1.2, "picture": PUFFS, "wears": true},
		{"tones": "sand", "many": 60, "shape": "ring", "reach": 0.5, "low": 0.08, "way": "aside", "speed": [6.0, 9.0], "drag": 4.4, "life": [0.4, 0.7], "wide": [6, 3], "tone": [-0.4, 0.8], "picture": "lit", "wears": true},
	],
	"black stone": [
		{"tones": "steam", "many": 70, "shape": "disc", "reach": 0.9, "low": 0.05, "way": "up", "speed": [1.2, 3.6], "drag": 1.4, "over": 0.35, "life": [0.8, 1.6], "wide": [5, 13], "tone": [-0.4, 1.2], "picture": PUFFS, "rim": true, "wears": true},
		{"tones": "crust", "many": 150, "shape": "disc", "reach": 1.05, "way": "up", "speed": 0.0, "life": [1.8, 2.4], "wide": [6, 6], "tone": [-0.4, 1.2], "darkens": 5.0, "lies": true},
		{"tones": "water", "many": 40, "shape": "disc", "reach": 0.8, "way": "aside", "speed": [0.2, 1.4], "lift": [1.4, 3.6], "falls": 9.8, "over": 0.3, "life": [0.4, 0.8], "wide": [2, 1], "tone": [-1.0, 0.6]},
	],
	"brick": [
		{"tones": "brick", "many": 170, "shape": "disc", "reach": 1.0, "way": "up", "speed": 0.0, "front": 3.0, "life": [1.4, 2.0], "wide": [6, 6], "tone": [-1.0, 0.0], "darkens": 2.6, "lies": true},
		{"tones": "steam", "many": 50, "shape": "disc", "reach": 0.9, "low": 0.05, "way": "up", "speed": [0.8, 2.2], "drag": 1.0, "front": 3.0, "over": 0.2, "life": [0.7, 1.3], "wide": [5, 11], "tone": [0.0, 1.2], "picture": PUFFS, "wears": true},
		{"tones": "fire", "many": 40, "shape": "disc", "reach": 0.9, "way": "up", "speed": [0.6, 1.8], "front": 3.0, "life": [0.3, 0.7], "wide": [4, 1], "tone": [-0.4, 0.8], "darkens": 2.6},
	],
	"glows in ice": [
		{"tones": "lit ice", "spikes": [12, 0.32, 1.35, 1.05, 7.0], "reach": 0.8, "front": 40.0, "life": 1.0, "goes_on": true},
		{"tones": "lightning", "many": 160, "crawl": [0.7, 5.0, 4, 0.8], "life": 1.0, "wide": [2, 2], "tone": -0.8, "goes_on": true},
		{"tones": "lightning", "many": 34, "shape": "ball", "reach": 0.8, "flat": 0.7, "low": 0.5, "way": "up", "speed": [0.1, 0.5], "life": [0.5, 1.2], "wide": [2, 1], "tone": [-0.6, 1.8], "goes_on": true},
		{"tones": "lit ice", "many": 170, "shape": "disc", "reach": 1.5, "way": "up", "speed": 0.0, "life": [0.6, 1.6], "wide": [4, 3], "tone": [0.6, 1.8], "outer": 1.4, "lies": true, "goes_on": true},
	],
	"geyser": [
		{"tones": "water", "many": 420, "shape": "disc", "reach": 0.17, "way": "up", "speed": [4.6, 9.2], "cone": 0.09, "falls": 9.8, "over": 1.0, "life": [0.9, 1.9], "wide": [6, 1], "tone": [0.2, 2.3], "rim": true},
		{"tones": "water", "many": 60, "shape": "disc", "reach": 0.1, "way": "up", "speed": [5.0, 9.6], "cone": 0.16, "falls": 9.8, "over": 1.0, "life": [1.0, 1.9], "wide": [3, 1], "tone": [-1.0, 0.8]},
		{"tones": "steam", "many": 120, "shape": "disc", "reach": 0.3, "low": 0.6, "way": "up", "speed": [4.0, 9.0], "cone": 0.42, "drag": 3.2, "at": 0.12, "over": 1.1, "life": [0.8, 1.5], "wide": [5, 14], "tone": [-0.4, 1.2], "picture": PUFFS, "wears": true},
		{"tones": "water", "many": 70, "shape": "ring", "reach": 0.3, "way": "aside", "speed": [1.4, 2.6], "drag": 1.4, "over": 1.4, "life": [0.6, 1.1], "wide": [4, 2], "tone": [-1.0, 1.0], "wears": true, "lies": true},
		{"tones": "water", "many": 60, "shape": "disc", "reach": 0.9, "way": "aside", "speed": [0.3, 1.2], "lift": [1.0, 2.6], "falls": 9.8, "at": 0.7, "over": 1.2, "life": [0.3, 0.6], "wide": [2, 1], "tone": [-1.0, 0.8]},
		{"tones": "stone", "many": 14, "shape": "disc", "reach": 0.2, "way": "aside", "speed": [0.6, 1.8], "lift": [3.0, 6.5], "falls": 9.8, "springs": 0.3, "life": [1.3, 2.0], "wide": [3, 3], "tone": [0.0, 1.0], "solid": true},
	],
	"rainbow": [
		{"tones": "rainbow", "many": 700, "shape": "arc", "reach": 2.3, "way": "up", "speed": 0.0, "over": 0.9, "even": true, "life": 1.0, "wide": [3, 3], "goes_on": true, "grows": false},
		{"tones": "gold", "many": 22, "shape": "ball", "reach": 0.4, "low": 0.3, "way": "up", "speed": [0.2, 0.9], "life": [0.6, 1.2], "wide": [8, 8], "tone": [-0.6, 0.8], "picture": "spark", "goes_on": true},
	],
	"whirlwind": [
		{"tones": "smoke", "many": 380, "shape": "disc", "reach": 0.26, "hollow": 0.7, "low": 0.06, "tall": 3.1, "way": "up", "speed": [0.3, 0.9], "life": [0.4, 0.9], "wide": [12, 7], "tone": [0.9, 1.7], "bands": [2, 4.0], "whirl": 1.35, "widens": 0.95, "picture": PUFFS, "rim": true, "goes_on": true},
		{"tones": "sand", "many": 50, "shape": "ring", "reach": 0.45, "low": 0.1, "way": "aside", "speed": [0.8, 2.2], "drag": 1.6, "life": [0.5, 1.1], "wide": [5, 11], "tone": [0.4, 1.6], "whirl": 0.6, "picture": PUFFS, "wears": true, "goes_on": true},
		{"tones": "earth", "many": 22, "shape": "disc", "reach": 0.5, "low": 0.3, "tall": 1.8, "way": "up", "speed": [0.2, 0.7], "life": [1.0, 1.8], "wide": [3, 3], "tone": [-0.4, 1.0], "whirl": 1.1, "widens": 0.6, "solid": true, "goes_on": true},
		{"tones": "nature", "many": 14, "shape": "disc", "reach": 0.5, "low": 0.2, "tall": 2.0, "way": "up", "speed": [0.2, 0.7], "life": [1.0, 1.8], "wide": [8, 8], "tone": [0.4, 2.0], "whirl": 1.0, "widens": 0.8, "picture": "leaf", "goes_on": true},
	],
	"glass wall": [
		{"tones": "fire", "many": 200, "shape": "wall", "reach": 1.0, "low": 0.1, "tall": 1.7, "way": "up", "speed": [0.0, 0.2], "over": 0.3, "life": [0.4, 0.8], "wide": [8, 3], "tone": [0.3, 1.3], "darkens": 1.8, "picture": ["lump", "puff"], "rim": true},
		{"tones": "fire", "many": 70, "shape": "wall", "reach": 0.95, "low": 0.1, "tall": 1.65, "way": "up", "speed": [0.0, 0.2], "over": 0.3, "life": [0.2, 0.5], "wide": [5, 1], "tone": [-1.0, 0.0]},
		{"tones": "sand", "many": 160, "shape": "ball", "reach": 1.7, "hollow": 0.6, "low": 0.9, "way": "in", "life": [0.25, 0.5], "wide": [3, 2], "tone": [0.0, 1.6]},
		{"tones": "glass", "many": 26, "shape": "wall", "reach": 0.95, "low": 0.1, "tall": 1.6, "way": "up", "speed": 0.0, "at": 0.6, "over": 0.8, "life": [0.2, 0.4], "wide": [8, 8], "tone": -1.0, "picture": "spark"},
	],
	"fairy lights": [
		# Round bulbs with a white heart, and now and then one twinkles.
		{"tones": "gold", "many": 15, "shape": "ball", "reach": 0.95, "flat": 0.42, "low": 0.42, "way": "up", "speed": 0.0, "life": [0.8, 1.8], "wide": [2, 2], "tone": -1.0, "twin": 5, "goes_on": true},
		{"tones": "gold", "many": 15, "shape": "ball", "reach": 0.95, "flat": 0.42, "low": 0.42, "way": "up", "speed": 0.0, "life": [0.8, 1.8], "wide": [5, 5], "tone": [1.0, 1.9], "twin": 5, "picture": "puff", "rim": true, "goes_on": true},
		{"tones": "petals", "many": 15, "shape": "ball", "reach": 0.95, "flat": 0.42, "low": 0.42, "way": "up", "speed": 0.0, "life": [0.8, 1.8], "wide": [2, 2], "tone": -1.0, "twin": 6, "goes_on": true},
		{"tones": "petals", "many": 15, "shape": "ball", "reach": 0.95, "flat": 0.42, "low": 0.42, "way": "up", "speed": 0.0, "life": [0.8, 1.8], "wide": [5, 5], "tone": [1.6, 2.4], "twin": 6, "picture": "puff", "rim": true, "goes_on": true},
		{"tones": "lit snow", "many": 15, "shape": "ball", "reach": 0.95, "flat": 0.42, "low": 0.42, "way": "up", "speed": 0.0, "life": [0.8, 1.8], "wide": [2, 2], "tone": -1.0, "twin": 7, "goes_on": true},
		{"tones": "lit snow", "many": 15, "shape": "ball", "reach": 0.95, "flat": 0.42, "low": 0.42, "way": "up", "speed": 0.0, "life": [0.8, 1.8], "wide": [5, 5], "tone": [1.0, 2.0], "twin": 7, "picture": "puff", "rim": true, "goes_on": true},
		{"tones": "gold", "many": 9, "shape": "ball", "reach": 0.95, "flat": 0.42, "low": 0.46, "way": "up", "speed": 0.0, "life": [0.3, 0.6], "wide": [8, 8], "tone": [-1.0, 0.0], "picture": "spark", "goes_on": true},
	],
	# --- For the other reactions ------------------------------------------------------------
	# The hiss when hot and wet meet.
	"hiss": [
		{"tones": "steam", "many": 60, "shape": "disc", "reach": 0.45, "low": 0.1, "way": "up", "speed": [1.4, 5.2], "cone": 0.3, "drag": 2.6, "over": 0.16, "life": [0.6, 1.3], "wide": [4, 13], "tone": [-0.4, 1.2], "picture": PUFFS, "rim": true, "wears": true},
		{"tones": "water", "many": 34, "shape": "disc", "reach": 0.4, "way": "aside", "speed": [0.6, 2.4], "lift": [1.4, 4.0], "falls": 9.8, "life": [0.4, 0.8], "wide": [2, 1], "tone": [-0.8, 1.2]},
	],
	# Embers on the wind.
	"sparks": [
		{"tones": "fire", "many": 60, "shape": "disc", "reach": 0.8, "low": 0.05, "way": "ahead", "speed": [2.4, 7.5], "cone": 0.4, "lift": [0.6, 3.0], "drag": 0.5, "falls": 3.2, "over": 0.7, "life": [0.8, 1.5], "wide": [3, 1], "tone": [-1.0, 0.4], "darkens": 2.6, "tail": 4, "gap": 0.028},
		{"tones": "fire", "many": 90, "shape": "disc", "reach": 0.85, "way": "ahead", "speed": [0.6, 2.6], "cone": 0.5, "lift": [0.6, 1.8], "over": 0.6, "life": [0.25, 0.5], "wide": [5, 1], "tone": [-0.8, 0.4], "darkens": 3.0},
		{"tones": "soot", "many": 16, "shape": "disc", "reach": 0.7, "low": 0.3, "way": "ahead", "speed": [1.0, 2.6], "lift": [0.3, 1.0], "over": 0.6, "life": [0.6, 1.1], "wide": [3, 8], "tone": [0.4, 1.4], "picture": PUFFS, "wears": true},
	],
	# Light that catches on something smooth, here and there.
	"glints": [
		{"tones": "glass", "many": 26, "shape": "disc", "reach": 1.0, "low": 0.1, "tall": 0.5, "way": "up", "speed": 0.0, "over": 1.2, "life": [0.16, 0.34], "wide": [8, 8], "tone": -1.0, "picture": "spark"},
		{"tones": "glass", "many": 5, "shape": "disc", "reach": 0.8, "low": 0.2, "tall": 0.4, "way": "up", "speed": 0.0, "over": 1.1, "life": 0.16, "wide": [16, 16], "tone": -1.0, "picture": "star"},
	],
	# It dries out and is carried off.
	"dust": [
		{"tones": "sand", "many": 46, "shape": "disc", "reach": 0.9, "low": 0.08, "way": "ahead", "speed": [0.6, 3.6], "cone": 0.35, "lift": [0.1, 1.0], "drag": 0.9, "over": 0.5, "life": [0.7, 1.4], "wide": [3, 11], "tone": [0.2, 1.8], "picture": PUFFS, "wears": true},
		{"tones": "sand", "many": 80, "shape": "disc", "reach": 1.0, "low": 0.02, "way": "ahead", "speed": [0.8, 4.4], "cone": 0.35, "lift": [0.2, 1.4], "drag": 0.8, "over": 0.6, "life": [0.5, 1.2], "wide": [2, 1], "tone": [-0.4, 1.6]},
	],
	# Flowers come up and open, those in the middle first.
	"blooms": [
		{"tones": "nature", "spikes": [16, 0.14, 0.5, 1.0, 1.8], "reach": 1.05, "front": 2.6, "life": [1.6, 2.1]},
		{"tones": "petals", "many": 11, "shape": "disc", "reach": 1.05, "low": 0.24, "tall": 0.26, "way": "up", "speed": 0.0, "at": 0.14, "front": 2.6, "life": [1.4, 1.9], "wide": [8, 16], "tone": [-0.4, 1.2], "picture": "flower"},
		{"tones": "petals", "many": 20, "shape": "disc", "reach": 1.1, "low": 0.12, "tall": 0.3, "way": "up", "speed": 0.0, "at": 0.1, "front": 2.6, "life": [1.3, 1.9], "wide": [8, 8], "tone": [-0.4, 3.0], "picture": "flower"},
		{"tones": "petals", "many": 16, "shape": "disc", "reach": 0.9, "low": 0.3, "way": "aside", "speed": [0.1, 0.8], "lift": [0.8, 2.2], "drag": 1.4, "falls": 1.6, "at": 0.2, "front": 2.6, "life": [1.0, 1.6], "wide": [8, 8], "tone": [0.0, 2.6], "curl": [0.2, 0.7], "picture": "petal"},
		{"tones": "gold", "many": 30, "shape": "disc", "reach": 1.0, "low": 0.1, "way": "up", "speed": [0.4, 1.4], "at": 0.1, "front": 2.6, "life": [0.6, 1.3], "wide": [1, 1], "tone": [-0.6, 1.0], "curl": [0.12, 0.7]},
	],
	# A white wall that drives past. It is wider than the others.
	"blizzard": [
		{"tones": "snow", "many": 70, "shape": "ball", "reach": 1.9, "flat": 0.55, "low": 1.05, "way": "ahead", "speed": [2.4, 4.4], "life": [0.6, 1.1], "wide": [6, 14], "tone": [0.4, 2.2], "picture": PUFFS, "wears": true, "goes_on": true},
		{"tones": "snow", "many": 130, "shape": "ball", "reach": 2.1, "flat": 0.6, "low": 1.2, "way": "ahead", "speed": [6.5, 9.5], "life": [0.25, 0.5], "wide": [3, 1], "tone": [-0.6, 1.4], "tail": 4, "gap": 0.012, "goes_on": true},
		{"tones": "snow", "many": 26, "shape": "ball", "reach": 1.9, "flat": 0.6, "low": 1.2, "way": "ahead", "speed": [3.0, 5.0], "life": [0.6, 1.0], "wide": [8, 8], "tone": [-0.8, 0.6], "curl": [0.24, 1.3], "picture": "snow", "goes_on": true},
	],
	# What lies about comes together and is hard.
	"packs": [
		{"tones": "snow", "many": 44, "shape": "ball", "reach": 1.1, "hollow": 0.6, "flat": 0.6, "low": 0.35, "way": "in", "over": 0.3, "life": [0.24, 0.42], "wide": [4, 6], "tone": [-0.4, 1.2], "solid": true},
		{"tones": "snow", "many": 70, "shape": "ball", "reach": 1.3, "hollow": 0.6, "flat": 0.6, "low": 0.35, "way": "in", "over": 0.3, "life": [0.2, 0.4], "wide": [2, 2], "tone": [-0.6, 1.4]},
		{"tones": "snow", "many": 34, "shape": "ring", "reach": 0.45, "low": 0.08, "way": "aside", "speed": [1.4, 3.4], "drag": 3.0, "at": 0.55, "over": 0.1, "life": [0.4, 0.8], "wide": [4, 9], "tone": [0.4, 1.8], "picture": PUFFS, "wears": true},
	],
	# Hot air that goes straight up and takes along whoever steps into it.
	"draught": [
		{"tones": "air", "many": 30, "shape": "disc", "reach": 0.62, "low": 0.1, "way": "up", "speed": [5.0, 8.0], "life": [0.4, 0.62], "wide": [2, 1], "tone": [-0.4, 1.0], "darkens": 1.6, "tail": 7, "gap": 0.02, "goes_on": true},
		{"tones": "steam", "many": 44, "shape": "disc", "reach": 0.42, "low": 0.05, "way": "up", "speed": [3.4, 6.4], "life": [0.4, 0.8], "wide": [4, 12], "tone": [0.2, 1.8], "curl": [0.08, 0.8], "picture": PUFFS, "wears": true, "goes_on": true},
		{"tones": "air", "many": 170, "shape": "jets", "jets": 1, "reach": 0.66, "way": "up", "speed": 4.2, "life": 0.8, "wide": [5, 1], "tone": -0.4, "darkens": 3.0, "whirl": 0.7, "winds": 2.5, "even": true, "goes_on": true},
		{"tones": "fire", "many": 26, "shape": "disc", "reach": 0.4, "way": "up", "speed": [2.4, 5.0], "life": [0.4, 0.9], "wide": [2, 1], "tone": [-0.6, 1.0], "darkens": 2.0, "curl": [0.1, 1.0], "goes_on": true},
	],
	# Where it leaves the ground. The air round it is drawn in.
	"draught's foot": [
		{"tones": "steam", "many": 34, "shape": "disc", "reach": 0.7, "low": 0.08, "way": "up", "speed": [0.6, 2.4], "drag": 0.6, "life": [0.5, 0.9], "wide": [6, 13], "tone": [0.4, 2.0], "outer": 0.8, "picture": PUFFS, "rim": true, "wears": true, "goes_on": true},
		{"tones": "air", "many": 18, "shape": "ring", "reach": 1.7, "hollow": 0.7, "low": 0.1, "way": "in", "life": [0.5, 0.8], "wide": [8, 8], "tone": [0.4, 1.8], "whirl": 0.35, "picture": "wisp", "goes_on": true},
		{"tones": "fire", "many": 14, "shape": "disc", "reach": 0.45, "low": 0.05, "way": "up", "speed": [0.8, 2.2], "life": [0.3, 0.6], "wide": [3, 1], "tone": [-0.4, 1.0], "darkens": 2.4, "goes_on": true},
	],
	# All the rain at once.
	"cloudburst": [
		{"tones": "cloud", "many": 60, "shape": "ball", "reach": 1.1, "flat": 0.34, "low": 3.0, "way": "any", "speed": [0.0, 0.2], "life": [1.6, 2.2], "wide": [13, 5], "tone": [1.4, 2.6], "picture": PUFFS, "rim": true, "wears": true},
		{"tones": "water", "many": 170, "shape": "disc", "reach": 0.8, "low": 2.8, "way": "down", "speed": [7.0, 7.6], "falls": 3.0, "over": 1.2, "life": 0.35, "wide": [6, 5], "tone": [-0.2, 1.8], "tail": 5, "gap": 0.022, "tail_darkens": 0.25},
		{"tones": "water", "many": 190, "shape": "ring", "reach": 0.8, "way": "aside", "speed": [0.8, 2.6], "lift": [1.0, 3.6], "falls": 9.8, "at": 0.3, "over": 1.3, "life": [0.3, 0.65], "wide": [4, 2], "tone": [-0.8, 1.6]},
		{"tones": "water", "many": 150, "shape": "ring", "reach": 0.8, "way": "aside", "speed": [2.0, 3.4], "drag": 1.2, "at": 0.3, "over": 1.3, "life": [0.6, 1.1], "wide": [5, 2], "tone": [-0.6, 2.0], "wears": true, "lies": true},
	],
	"hail": [
		{"tones": "smoke", "many": 90, "shape": "ball", "reach": 1.3, "flat": 0.32, "low": 3.2, "way": "any", "speed": [0.0, 0.2], "life": [1.3, 2.4], "wide": [9, 14], "tone": [0.6, 2.2], "whirl": 0.07, "picture": PUFFS, "rim": true, "wears": true, "goes_on": true},
		{"tones": "ice", "many": 80, "shape": "disc", "reach": 1.25, "low": 3.0, "way": "down", "speed": [6.0, 8.0], "cone": 0.06, "falls": 9.8, "springs": 0.42, "life": [0.7, 1.1], "wide": [2, 2], "tone": [-0.8, 0.6], "solid": true, "goes_on": true},
		{"tones": "snow", "many": 40, "shape": "disc", "reach": 1.25, "low": 3.0, "way": "down", "speed": [9.0, 11.0], "life": 0.28, "wide": [2, 1], "tone": [0.0, 1.6], "tail": 5, "gap": 0.012, "goes_on": true},
		{"tones": "ice", "many": 60, "shape": "disc", "reach": 1.2, "way": "aside", "speed": [0.4, 1.8], "lift": [0.8, 2.4], "falls": 9.8, "life": [0.2, 0.5], "wide": [2, 1], "tone": [-0.8, 1.0], "goes_on": true},
	],
	# As a pinch of pollen goes up in a flame: all light, and nothing burns.
	"flash": [
		{"tones": "gold", "many": 510, "shape": "rays", "rays": 17, "above": 0.2, "reach": 2.3, "low": 0.9, "way": "out", "speed": 0.0, "life": 0.16, "wide": [8, 6], "tapers": 0.9, "tone": -1.0, "grows": false},
		{"tones": "gold", "many": 90, "shape": "ball", "reach": 0.3, "low": 0.9, "way": "out", "speed": [0.5, 6.0], "drag": 7.0, "falls": -0.8, "life": [0.16, 0.34], "wide": [7, 2], "tone": [-1.0, 0.0]},
		{"tones": "gold", "many": 100, "shape": "ball", "reach": 0.4, "low": 0.9, "way": "out", "speed": [1.5, 9.0], "drag": 7.0, "falls": -0.8, "life": [0.26, 0.52], "wide": [12, 4], "tone": [0.4, 1.2], "quick": 0.6, "darkens": 1.8, "picture": PUFFS, "rim": true},
		{"tones": "gold", "many": 70, "shape": "ball", "reach": 1.5, "flat": 0.6, "low": 0.95, "way": "any", "speed": [0.0, 0.4], "at": 0.12, "over": 0.5, "life": [0.16, 0.5], "wide": [8, 8], "tone": [-1.0, 0.4], "picture": "spark"},
		{"tones": "gold", "many": 90, "shape": "ball", "reach": 1.4, "flat": 0.6, "low": 0.95, "way": "up", "speed": [-0.5, 0.2], "at": 0.12, "life": [0.5, 1.3], "wide": [2, 1], "tone": [-0.8, 1.0], "darkens": 2.0, "curl": [0.1, 0.6]},
	],
	# Yellow with a dark tail, and none of them flies straight.
	"bees": [
		{"tones": "gold", "many": 15, "shape": "ball", "reach": 0.75, "flat": 0.6, "low": 0.9, "way": "any", "speed": [0.2, 0.8], "life": [1.5, 2.6], "wide": [3, 3], "tone": [0.6, 1.4], "curl": [0.34, 1.0], "goes_on": true, "twin": 7},
		{"tones": "soot", "many": 15, "shape": "ball", "reach": 0.75, "flat": 0.6, "low": 0.9, "at": 0.03, "way": "any", "speed": [0.2, 0.8], "life": [1.5, 2.6], "wide": [2, 2], "tone": [2.4, 3.0], "curl": [0.34, 1.0], "goes_on": true, "twin": 7},
		{"tones": "air", "many": 15, "shape": "ball", "reach": 0.75, "flat": 0.6, "low": 0.97, "at": 0.02, "way": "any", "speed": [0.2, 0.8], "life": [1.5, 2.6], "wide": [1, 1], "tone": -1.0, "curl": [0.34, 1.0], "goes_on": true, "twin": 7},
	],
	# From one place to another: a stem that holds on to something.
	"vine": [
		{"tones": "nature", "many": 170, "bolt": [0.3, 4.0, 0], "life": 1.0, "wide": [3, 3], "tone": [0.8, 2.4], "goes_on": true, "grows": false},
		{"tones": "nature", "many": 14, "bolt": [0.34, 4.0, 0], "life": 1.0, "wide": [8, 8], "tone": [0.0, 1.4], "picture": "leaf", "goes_on": true, "grows": false},
	],
	# From one place to another: small squares that run along a straight line.
	"ripples": [
		# Water that bears a stone: rings run out from under it, and it drips.
		{"tones": "water", "many": 150, "shape": "ring", "reach": 0.82, "way": "aside", "speed": 0.42, "life": 1.2, "groups": 3, "over": 1.2, "wide": [3, 2], "tone": [0.4, 2.0], "wears": true, "lies": true, "goes_on": true},
		{"tones": "water", "many": 200, "shape": "disc", "reach": 0.9, "way": "up", "speed": 0.0, "life": [0.5, 1.0], "wide": [4, 4], "tone": [1.6, 3.2], "wears": true, "lies": true, "goes_on": true},
		{"tones": "water", "many": 9, "shape": "ring", "reach": 0.78, "low": 0.2, "way": "up", "speed": 0.0, "falls": 9.8, "life": [0.2, 0.24], "wide": [2, 2], "tone": [0.0, 1.0], "goes_on": true},
	],
	"points to": [
		{"tones": "lightning", "many": 60, "bolt": [0.05, 9.0, 0], "life": 1.0, "wide": [2, 2], "tone": [-1.0, 0.2], "goes_on": true, "grows": false},
		{"tones": "lightning", "many": 60, "bolt": [0.05, 9.0, 0], "life": 1.0, "wide": [4, 4], "tone": [1.6, 2.6], "goes_on": true, "grows": false},
	],
	"blast": [
		# It draws breath,
		{"tones": "fire", "many": 26, "shape": "ball", "reach": 1.0, "hollow": 0.6, "low": 0.7, "way": "in", "life": [0.17, 0.25], "wide": [2, 1], "tone": 0.0},
		{"tones": "lightning", "many": 12, "shape": "ball", "reach": 0.9, "hollow": 0.6, "low": 0.7, "way": "in", "life": [0.17, 0.25], "wide": [2, 1], "tone": 0.0},
		# goes off,
		{"tones": "fire", "many": 442, "shape": "rays", "rays": 13, "above": 0.15, "reach": 1.7, "low": 0.7, "way": "out", "speed": 0.0, "at": 0.165, "life": 0.08, "wide": [9, 9], "tapers": 0.9, "tone": -1.0, "grows": false},
		{"tones": "fire", "many": 1, "low": 0.7, "at": 0.165, "life": 0.16, "wide": [24, 32], "tone": -1.0, "picture": "puff", "grows": false},
		{"tones": "fire", "many": 90, "shape": "ball", "reach": 0.2, "low": 0.7, "way": "out", "speed": [0.5, 6.0], "cone": 0.25, "drag": 8.0, "falls": -2.2, "at": 0.165, "life": [0.2, 0.4], "wide": [7, 2], "tone": [-1.0, -0.2], "darkens": 2.0},
		{"tones": "fire", "many": 120, "shape": "ball", "reach": 0.3, "low": 0.7, "way": "out", "speed": [1.5, 10.5], "cone": 0.25, "drag": 8.0, "falls": -2.2, "at": 0.165, "life": [0.34, 0.68], "wide": [14, 6], "tone": [0.6, 1.2], "quick": 0.6, "darkens": 2.4, "picture": PUFFS, "rim": true},
		{"tones": "soot", "many": 100, "shape": "ball", "reach": 0.3, "low": 0.7, "way": "out", "speed": [0.5, 7.5], "cone": 0.3, "drag": 6.5, "falls": -3.0, "at": 0.3, "over": 0.16, "life": [0.8, 1.6], "wide": [6, 15], "tone": [1.6, 2.6], "darkens": -1.2, "picture": PUFFS, "wears": true},
		# and throws things about.
		{"tones": "fire", "many": 26, "shape": "ball", "reach": 0.2, "low": 0.6, "way": "out", "speed": [5.0, 10.0], "lift": [0.5, 3.0], "drag": 1.4, "falls": 9.8, "springs": 0.4, "at": 0.165, "life": [0.5, 1.1], "wide": [2, 1], "tone": [-1.0, 0.0], "darkens": 2.6, "tail": 4, "gap": 0.02},
		{"tones": "earth", "many": 16, "shape": "disc", "reach": 0.4, "low": 0.1, "way": "aside", "speed": [2.0, 4.5], "lift": [3.5, 6.0], "falls": 9.8, "springs": 0.3, "at": 0.25, "life": [1.2, 1.9], "wide": [3, 2], "tone": [0.0, 1.0], "solid": true},
		{"tones": "sand", "many": 70, "shape": "ring", "reach": 0.35, "low": 0.08, "way": "aside", "speed": [6.0, 9.0], "drag": 5.0, "at": 0.165, "life": [0.35, 0.65], "wide": [5, 3], "tone": [-0.2, 1.0], "picture": "lit", "wears": true},
	],

	# --- What the game needs beside those --------------------------------------------------------
	# These are the main game thread's. A lump that flies by itself: the crust of it is one drawing
	# long, so it is always in front, and what it leaves behind falls as fast as it does, so that
	# its tail lies on the way that it took.
	"lava lump": [
		{"tones": "fire", "many": 32, "shape": "ball", "reach": 0.06, "way": "any", "speed": [0.0, 0.35], "falls": 9.8, "life": [0.14, 0.5], "wide": [6, 2], "tone": [0.4, 1.4], "darkens": 2.2, "rim": true, "goes_on": true, "grows": false},
		{"tones": "soot", "many": 12, "shape": "ball", "reach": 0.05, "way": "any", "speed": [0.0, 0.3], "falls": 9.2, "life": [0.5, 0.85], "wide": [4, 7], "tone": [0.4, 1.6], "picture": PUFFS, "wears": true, "goes_on": true, "grows": false},
		{"tones": "crust", "many": 13, "shape": "ball", "reach": 0.1, "way": "any", "life": 0.0834, "wide": [4, 4], "tone": [0.6, 2.4], "picture": "lump", "rim": true, "goes_on": true, "grows": false},
		{"tones": "fire", "many": 7, "shape": "ball", "reach": 0.13, "way": "any", "life": 0.0834, "wide": [2, 2], "tone": [-0.2, 1.2], "goes_on": true, "grows": false},
	],
	# A spark that the wind has: one bright square, and the way that it came.
	"ember": [
		{"tones": "fire", "many": 14, "shape": "ball", "reach": 0.03, "way": "any", "speed": [0.0, 0.25], "falls": 1.2, "life": [0.16, 0.5], "wide": [3, 1], "tone": [-0.4, 1.2], "darkens": 2.4, "goes_on": true, "grows": false},
		{"tones": "fire", "many": 4, "shape": "ball", "reach": 0.03, "way": "any", "life": 0.0834, "wide": [4, 4], "tone": [-1.0, 0.4], "goes_on": true, "grows": false},
	],
	# Mud that is all water below: its skin creeps, and fat bubbles come up in it and burst.
	"bog": [
		{"tones": "mud", "many": 150, "shape": "disc", "reach": 1.35, "way": "up", "speed": 0.0, "life": [1.4, 3.4], "wide": [7, 6], "tone": [0.4, 3.2], "wears": true, "lies": true, "goes_on": true},
		{"tones": "mud", "many": 13, "shape": "disc", "reach": 1.05, "low": 0.03, "way": "up", "speed": 0.07, "life": [0.7, 1.7], "wide": [2, 9], "tone": [-0.4, 0.8], "picture": "bubble", "rim": true, "goes_on": true},
		{"tones": "mud", "many": 16, "shape": "disc", "reach": 1.05, "way": "aside", "speed": [0.1, 0.5], "lift": [0.8, 1.9], "falls": 9.8, "life": [0.3, 0.42], "wide": [2, 1], "tone": [-0.8, 0.8], "goes_on": true},
	],
	# Something comes up out of the ground, or rolls over it: crumbs, and a little dust.
	# A hard lump comes down and bounces.
	"chips": [
		{"tones": "ice", "many": 9, "shape": "disc", "reach": 0.05, "way": "aside", "speed": [0.5, 1.9], "lift": [0.8, 2.3], "falls": 9.8, "springs": 0.3, "life": [0.3, 0.6], "wide": [2, 1], "tone": [-1.0, 0.8], "grows": false},
		{"tones": "snow", "many": 5, "shape": "disc", "reach": 0.06, "low": 0.03, "way": "aside", "speed": [0.4, 1.2], "drag": 3.0, "life": [0.25, 0.5], "wide": [3, 7], "tone": [0.4, 1.6], "picture": PUFFS, "wears": true, "grows": false},
	],
	# A pane flies out of its frame. Its middle is a metre and a bit over where this plays.
	"shatters": [
		{"tones": "glass", "many": 34, "shape": "wall", "reach": 0.32, "low": 0.8, "tall": 0.8, "way": "ahead", "speed": [0.3, 2.6], "cone": 0.5, "lift": [0.0, 1.4], "falls": 9.8, "springs": 0.22, "life": [0.6, 1.1], "wide": [8, 8], "tone": [-0.8, 1.6], "picture": ["shard", "chip", "shard"]},
		{"tones": "glass", "many": 60, "shape": "wall", "reach": 0.34, "low": 0.8, "tall": 0.8, "way": "ahead", "speed": [0.3, 3.4], "cone": 0.6, "lift": [0.0, 1.8], "falls": 9.8, "springs": 0.3, "life": [0.5, 1.2], "wide": [2, 1], "tone": [-1.0, 1.0]},
		{"tones": "glass", "many": 7, "shape": "wall", "reach": 0.3, "low": 0.85, "tall": 0.7, "way": "up", "speed": 0.0, "over": 0.12, "life": [0.1, 0.18], "wide": [16, 16], "tone": -1.0, "picture": "star"},
	],
	"clods": [
		{"tones": "earth", "many": 30, "shape": "disc", "reach": 0.32, "way": "aside", "speed": [0.2, 1.3], "lift": [0.9, 2.8], "falls": 9.8, "springs": 0.22, "life": [0.7, 1.2], "wide": [4, 3], "tone": [0.0, 1.6], "solid": true},
		{"tones": "sand", "many": 14, "shape": "ring", "reach": 0.26, "way": "aside", "speed": [0.6, 1.6], "drag": 3.0, "life": [0.4, 0.8], "wide": [4, 8], "tone": [0.6, 1.8], "picture": PUFFS, "wears": true},
	],
	# A ball of snow flies to pieces.
	"bursts": [
		{"tones": "snow", "many": 60, "shape": "ball", "reach": 0.35, "way": "out", "speed": [0.8, 3.6], "lift": [0.4, 2.0], "drag": 1.4, "falls": 8.0, "springs": 0.12, "life": [0.6, 1.1], "wide": [6, 3], "tone": [-0.4, 1.6], "solid": true},
		{"tones": "snow", "many": 44, "shape": "ball", "reach": 0.4, "way": "out", "speed": [0.6, 2.8], "drag": 3.2, "falls": 0.6, "life": [0.5, 1.1], "wide": [6, 13], "tone": [0.2, 1.8], "picture": PUFFS, "wears": true},
		{"tones": "snow", "many": 80, "shape": "ball", "reach": 0.4, "way": "out", "speed": [1.0, 5.4], "drag": 2.2, "falls": 4.0, "life": [0.5, 1.2], "wide": [2, 1], "tone": [-0.8, 1.0]},
	],
	# What is left of a fire in a hole: a thread of smoke, and now and then a spark.
	"smoulders": [
		{"tones": "soot", "many": 14, "shape": "disc", "reach": 0.34, "low": 0.1, "way": "up", "speed": [0.4, 0.8], "life": [1.4, 2.4], "wide": [3, 9], "tone": [0.4, 1.8], "darkens": -0.8, "curl": [0.14, 0.4], "picture": PUFFS, "wears": true, "goes_on": true},
		{"tones": "fire", "many": 9, "shape": "disc", "reach": 0.5, "low": 0.05, "way": "up", "speed": [0.5, 1.4], "life": [0.5, 1.1], "wide": [2, 1], "tone": [-0.4, 1.0], "darkens": 2.0, "curl": [0.1, 0.9], "goes_on": true},
	],
	# Where a rainbow ends gold comes up.
	# What a geyser does between two bursts: steam comes up, and it spits.
	"vent": [
		{"tones": "steam", "many": 22, "shape": "disc", "reach": 0.26, "low": 0.1, "way": "up", "speed": [0.5, 1.1], "life": [0.9, 1.7], "wide": [4, 11], "tone": [0.0, 1.8], "darkens": -0.6, "curl": [0.12, 0.5], "picture": PUFFS, "wears": true, "goes_on": true},
		{"tones": "water", "many": 16, "shape": "disc", "reach": 0.24, "low": 0.05, "way": "up", "speed": [0.7, 1.9], "cone": 0.35, "falls": 9.8, "life": [0.25, 0.5], "wide": [2, 1], "tone": [-1.0, 1.4], "goes_on": true},
	],
	# Small lights that go up among reeds, as the sea lights up where something stirs it.
	"living lights": [
		{"tones": "glass", "many": 34, "shape": "disc", "reach": 1.05, "low": 0.1, "tall": 1.1, "way": "up", "speed": [0.03, 0.2], "life": [1.4, 2.8], "wide": [1, 1], "tone": [-1.0, 0.8], "curl": [0.12, 0.5], "goes_on": true},
		{"tones": "lit snow", "many": 12, "shape": "disc", "reach": 1.1, "low": 0.1, "tall": 0.9, "way": "up", "speed": [0.02, 0.14], "life": [1.6, 3.0], "wide": [2, 1], "tone": [-0.4, 1.4], "curl": [0.14, 0.4], "goes_on": true},
		{"tones": "glass", "many": 5, "shape": "disc", "reach": 0.95, "low": 0.3, "tall": 0.9, "way": "up", "speed": 0.0, "life": [0.25, 0.5], "wide": [8, 8], "tone": [-1.0, 0.0], "picture": "spark", "goes_on": true},
	],
	# A bank of it that lies on the ground, wider than it is high, with thin ends that trail off.
	"fog": [
		{"tones": "steam", "many": 64, "shape": "disc", "reach": 0.98, "low": 0.16, "tall": 0.2, "way": "aside", "speed": [0.02, 0.1], "life": [2.2, 3.8], "wide": [12, 19], "tone": [1.0, 2.6], "curl": [0.06, 0.2], "picture": PUFFS, "wears": true, "goes_on": true},
		{"tones": "steam", "many": 40, "shape": "disc", "reach": 0.8, "low": 0.3, "tall": 0.4, "way": "aside", "speed": [0.02, 0.14], "life": [2.0, 3.4], "wide": [10, 16], "tone": [0.2, 1.4], "curl": [0.08, 0.2], "picture": PUFFS, "wears": true, "goes_on": true},
		{"tones": "steam", "many": 40, "shape": "ring", "reach": 1.2, "hollow": 0.2, "low": 0.07, "tall": 0.24, "way": "aside", "speed": [0.05, 0.3], "life": [1.6, 2.8], "wide": [8, 8], "tone": [1.4, 2.8], "picture": "wisp", "wears": true, "goes_on": true},
	],
	# The light catches something small.
	"twinkles": [
		{"tones": "glass", "many": 5, "shape": "ball", "reach": 0.5, "low": 0.0, "way": "up", "speed": 0.0, "over": 0.3, "life": [0.16, 0.34], "wide": [5, 5], "tone": -1.0, "picture": "star"},
		{"tones": "glass", "many": 6, "shape": "ball", "reach": 0.6, "low": 0.0, "way": "up", "speed": [0.0, 0.2], "over": 0.35, "life": [0.16, 0.5], "wide": [1, 1], "tone": [-1.0, 0.6]},
	],
	"rainbow end": [
		{"tones": "gold", "many": 26, "shape": "disc", "reach": 0.45, "way": "up", "speed": [0.3, 1.1], "life": [0.7, 1.5], "wide": [8, 8], "tone": [-0.6, 0.8], "curl": [0.08, 0.6], "picture": "spark", "goes_on": true},
		{"tones": "gold", "many": 30, "shape": "ring", "reach": 0.5, "way": "up", "speed": [0.2, 0.7], "life": [0.4, 0.9], "wide": [2, 1], "tone": [-0.4, 1.2], "whirl": 0.35, "goes_on": true},
	],
}
