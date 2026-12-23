class_name Items
extends RefCounted
## Every item: its real weight, its tags, its shape and how it is held. The tags say what
## it is made of, mostly the first, and what is special about it: see Tags.
## `area` is the face it shows to the wind in square metres. `grip` is the point
## the hand holds. What is `fixed` can't be picked up, and what is `rooted` stands
## fast in the ground. What `bakes` says so when it does, and what has a `drag` flutters
## down.

## A root of glass is this long, and this much of it is in the ground when it is made. And a
## block of snow is this big, all in metres.
const ROOT_IS_LONG := 0.6
const ROOT_IS_IN := 0.49
const BLOCK := Vector3(0.44, 0.25, 0.27)

const ITEMS := {
	"book": {name = "Book of marks", kg = 0.9, tags = ["leather", "paper"], area = 0.02, box = Vector3(0.22, 0.046, 0.28), grip = Vector3(-0.1, 0.02, 0.07), hold = Vector3(1.3, 0.3, PI),
		about = "Every spell you make stays on its own page in it. Carry it with a quill and ink."},
	"quill": {name = "Quill", kg = 0.005, tags = ["feather"], area = 0.006, box = Vector3(0.036, 0.3, 0.012), low = -0.02, grip = Vector3(0.002, 0.05, 0), hold = Vector3(-0.5, 0, -0.35),
		about = "Hold it and press Draw to make a spell."},
	"ink": {name = "Waking ink", kg = 0.25, tags = ["clay"], area = 0.006, drum = Vector2(0.036, 0.108), dips = 20, grip = Vector3(0, 0.05, 0),
		about = "Each new spell takes one dip. A pool of water at your feet fills the bottle."},
	"paper": {name = "Paper", kg = 0.005, tags = ["paper"], area = 0.004, box = Vector3(0.21, 0.016, 0.26), count = 12, most = 24, grip = Vector3(0, 0, 0.1),
		about = "Ordinary paper. It burns well."},
	"lantern": {name = "Horn lantern", kg = 0.9, tags = ["iron"], area = 0.05, drum = Vector2(0.085, 0.31), wick = Vector3(0, 0.1, 0), sheltered = true, grip = Vector3(0, 0.35, 0),
		about = "Its flame can't be blown out or doused."},
	"candle": {name = "Candle", kg = 0.12, tags = ["tallow"], area = 0.004, drum = Vector2(0.045, 0.12), wick = Vector3(0, 0.13, 0), grip = Vector3(0, 0.01, 0),
		about = "A bare flame. Wind and water put it out."},
	"pail": {name = "Pail", kg = 2.0, tags = ["wood", "iron"], area = 0.08, drum = Vector2(0.145, 0.28), litres = 10.0, water = [0.03, 0.112, 0.25, 0.14], grip = Vector3(0, 0.44, 0), stance = "hang", big = true,
		about = "Holds 10 litres to carry and pour."},
	"jug": {name = "Mended jug", kg = 1.2, tags = ["clay"], breaks_into = ["shard_1", "shard_2", "shard_3", "shard_4"], area = 0.04, drum = Vector2(0.095, 0.26), litres = 1.5, water = [0.02, 0.075, 0.225, 0.043], grip = Vector3(0.12, 0.19, 0), hold = Vector3(0, 1.57, 0),
		about = "Holds a litre and a half."},
	"slip": {name = "Pot of slip", kg = 0.4, tags = ["clay", "water"], area = 0.008, drum = Vector2(0.052, 0.104), grip = Vector3(0, 0.05, 0), bakes = "The clay has baked hard. It's no use for mending now.",
		about = "Wet clay, the kind that a broken jug is mended with."},
	"besom": {name = "Besom", kg = 1.0, tags = ["wood", "straw"], area = 0.08, hull = true, grip = Vector3(0, 0.95, 0),
		about = "Birch twigs on a hazel stick. The market is swept with it."},
	"locket": {name = "Keepsake locket", kg = 0.03, tags = ["brass", "opens"], area = 0.0006, box = Vector3(0.04, 0.065, 0.014), grip = Vector3(0, 0.064, 0),
		about = "Somebody has lost it."},
	"thread": {name = "Red thread", kg = 0.03, tags = ["cloth"], area = 0.0012, drum = Vector2(0.028, 0.06), grip = Vector3(0, 0.03, 0),
		about = "Red silk on a reel. A breath of wind carries it off."},
	"plant": {name = "Potted plant", kg = 1.2, tags = ["clay", "soil", "plant"], area = 0.02, drum = Vector2(0.074, 0.125), model = "pot_wilted", soil = 0.5, grip = Vector3(0, 0.07, 0.07),
		about = "It needs water before anything can wake it."},
	"shard_1": {name = "Jug piece", kg = 0.3, tags = ["clay"], area = 0.01, hull = true, shard = true, grip = Vector3(0.07, 0.1, 0.05), about = "One piece of a broken jug."},
	"shard_2": {name = "Jug piece", kg = 0.3, tags = ["clay"], area = 0.01, hull = true, shard = true, grip = Vector3(0.07, 0.1, -0.05), about = "One piece of a broken jug."},
	"shard_3": {name = "Jug piece", kg = 0.3, tags = ["clay"], area = 0.01, hull = true, shard = true, grip = Vector3(-0.07, 0.1, -0.05), about = "One piece of a broken jug."},
	"shard_4": {name = "Jug piece", kg = 0.3, tags = ["clay"], area = 0.01, hull = true, shard = true, grip = Vector3(-0.07, 0.1, 0.05), about = "One piece of a broken jug."},
	"print_in_brick": {name = "Print in brick", kg = 2.6, tags = ["clay"], area = 0.03, box = Vector3(0.26, 0.04, 0.44), paint = preload("res://items/print_in_brick.png"), grip = Vector3(0, 0.02, 0.16), hold = Vector3(1.2, 0.2, 0),
		about = "The print of your own boot, baked in brick. Nothing will wipe it away now."},
	"glass_root": {name = "Glass root", kg = 0.6, tags = ["glass"], area = 0.03, hull = true, grip = Vector3(0, 0.46, 0), hold = Vector3(0.5, 0, 0.3),
		about = "Lightning has melted its own way into the ground, and this is what is left of it. No two are alike."},
	"snow_block": {name = "Snow block", kg = 8.0, tags = ["ice"], area = 0.06, box = BLOCK, grip = Vector3(0, 0.06, 0.1), stance = "hang", big = true,
		about = "Snow that is packed hard. Put one on another and you have a wall. A fire melts it."},
	"leaf": {name = "Dry leaf", kg = 0.001, tags = ["plant"], area = 0.0012, box = Vector3(0.05, 0.01, 0.026), drag = 2.5, fixed = true},
	"page": {name = "Page", kg = 0.9, tags = ["leather", "paper"], area = 0.03, box = Vector3(0.42, 0.04, 0.28), model = "book_open", hand = "left", stance = "read", grip = Vector3(-0.103, -0.0254, 0.0387), hold = Vector3(0.75, 0, 0)},
	"fire_basket": {name = "Fire basket", kg = 40.0, tags = ["iron"], area = 0.1, drum = Vector2(0.08, 2.34), wick = Vector3(0, 2.2, 0), flame = 0.5, big = true, fixed = true, rooted = true},
	"chair": {name = "Chair", kg = 4.0, tags = ["wood"], area = 0.2, seat = true, big = true, fixed = true},
}


static func make(id: String) -> Thing:
	var thing := Thing.new()
	thing.set_up(id, ITEMS[id])
	return thing


## A tile with the print of a left foot in it, or of a right one.
static func print_in_brick(left: bool) -> Thing:
	var thing := Thing.new()
	thing.set_up("print_in_brick", (ITEMS.print_in_brick as Dictionary).merged({model = "print_in_brick" if left else "print_in_brick_right"}))
	return thing
