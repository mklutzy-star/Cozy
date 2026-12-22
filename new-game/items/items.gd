class_name Items
extends RefCounted
## Every item: its real weight, what it is made of, its shape and how it is held.
## `area` is the face it shows to the wind in square metres. `grip` is the point
## the hand holds. `helps` is the spell it makes stronger. What is `fixed` can't be
## picked up, and what is `rooted` stands fast in the ground.

const ITEMS := {
	"book": {name = "Book of marks", kg = 0.9, stuff = "leather", area = 0.02, box = Vector3(0.22, 0.046, 0.28), grip = Vector3(-0.1, 0.02, 0.07), hold = Vector3(1.3, 0.3, PI),
		about = "Every spell you make stays on its own page in it. Carry it with a quill and ink."},
	"quill": {name = "Quill", kg = 0.005, stuff = "feather", area = 0.006, box = Vector3(0.036, 0.3, 0.012), low = -0.02, grip = Vector3(0.002, 0.05, 0), hold = Vector3(-0.5, 0, -0.35),
		about = "Hold it and press Draw to make a spell."},
	"ink": {name = "Waking ink", kg = 0.25, stuff = "clay", area = 0.006, drum = Vector2(0.036, 0.108), dips = 20, grip = Vector3(0, 0.05, 0),
		about = "Each new spell takes one dip. A pool of dark water fills the bottle."},
	"paper": {name = "Paper", kg = 0.005, stuff = "paper", area = 0.004, box = Vector3(0.21, 0.016, 0.26), count = 12, most = 24, grip = Vector3(0, 0, 0.1),
		about = "Ordinary paper. It burns well."},
	"lantern": {name = "Horn lantern", kg = 0.9, stuff = "iron", area = 0.05, drum = Vector2(0.085, 0.31), wick = Vector3(0, 0.1, 0), sheltered = true, grip = Vector3(0, 0.35, 0), helps = "fire",
		about = "Its flame can't be blown out or doused."},
	"candle": {name = "Candle", kg = 0.12, stuff = "tallow", area = 0.004, drum = Vector2(0.045, 0.12), wick = Vector3(0, 0.13, 0), grip = Vector3(0, 0.01, 0),
		about = "A bare flame. Wind and water put it out."},
	"pail": {name = "Pail", kg = 2.0, stuff = "wood", area = 0.08, drum = Vector2(0.145, 0.28), litres = 10.0, water = [0.03, 0.112, 0.25, 0.14], grip = Vector3(0, 0.44, 0), stance = "hang", big = true, helps = "water",
		about = "Holds 10 litres to carry and pour."},
	"jug": {name = "Mended jug", kg = 1.2, stuff = "clay", area = 0.04, drum = Vector2(0.095, 0.26), litres = 1.5, water = [0.02, 0.075, 0.225, 0.043], grip = Vector3(0.12, 0.19, 0), hold = Vector3(0, 1.57, 0),
		about = "Holds a litre and a half."},
	"slip": {name = "Pot of slip", kg = 0.4, stuff = "clay", area = 0.008, drum = Vector2(0.052, 0.104), grip = Vector3(0, 0.05, 0), helps = "earth",
		about = "Wet clay. Carry it and Mend can fill one missing piece."},
	"besom": {name = "Besom", kg = 1.0, stuff = "wood", area = 0.08, hull = true, grip = Vector3(0, 0.95, 0), helps = "wind",
		about = "Carry it and Sweep reaches twice as far."},
	"locket": {name = "Keepsake locket", kg = 0.03, stuff = "brass", area = 0.0006, box = Vector3(0.04, 0.065, 0.014), grip = Vector3(0, 0.064, 0), helps = "spirit",
		about = "Carry it and Keep company shows its owner."},
	"thread": {name = "Red thread", kg = 0.03, stuff = "thread", area = 0.0012, drum = Vector2(0.028, 0.06), grip = Vector3(0, 0.03, 0), helps = "barrier",
		about = "Tie it between two posts to make a gap for Threshold."},
	"plant": {name = "Potted plant", kg = 1.2, stuff = "clay", area = 0.02, drum = Vector2(0.074, 0.125), model = "pot_wilted", soil = 0.5, grip = Vector3(0, 0.07, 0.07), helps = "nature",
		about = "It needs water before Quicken can wake it."},
	"shard_1": {name = "Jug piece", kg = 0.3, stuff = "clay", area = 0.01, hull = true, shard = true, grip = Vector3(0.07, 0.1, 0.05), about = "One piece of a broken jug."},
	"shard_2": {name = "Jug piece", kg = 0.3, stuff = "clay", area = 0.01, hull = true, shard = true, grip = Vector3(0.07, 0.1, -0.05), about = "One piece of a broken jug."},
	"shard_3": {name = "Jug piece", kg = 0.3, stuff = "clay", area = 0.01, hull = true, shard = true, grip = Vector3(-0.07, 0.1, -0.05), about = "One piece of a broken jug."},
	"shard_4": {name = "Jug piece", kg = 0.3, stuff = "clay", area = 0.01, hull = true, shard = true, grip = Vector3(-0.07, 0.1, 0.05), about = "One piece of a broken jug."},
	"glow_stone": {name = "Glowing stone", kg = 0.3, stuff = "stone", area = 0.004, box = Vector3(0.1, 0.075, 0.085), grip = Vector3(0, 0.03, 0),
		about = "Light has gone into it. Carry it, or leave it where you want to see."},
	"leaf": {name = "Dry leaf", kg = 0.001, stuff = "leaf", area = 0.0012, box = Vector3(0.05, 0.01, 0.026), fixed = true},
	"spell_sheet": {name = "Spell paper", kg = 0.005, stuff = "paper", area = 0.02, box = Vector3(0.2, 0.25, 0.01), low = -0.125, model = "leaf", grip = Vector3(0, -0.1, 0)},
	"spell": {name = "Spell", kg = 0.005, stuff = "paper", area = 0.02, box = Vector3(0.2, 0.25, 0.01), low = -0.125, model = "leaf", stance = "spell", grip = Vector3(-0.03, -0.09, 0.02)},
	"page": {name = "Page", kg = 0.9, stuff = "leather", area = 0.03, box = Vector3(0.42, 0.04, 0.28), model = "book_open", hand = "left", stance = "read", grip = Vector3(-0.103, -0.0254, 0.0387), hold = Vector3(0.75, 0, 0)},
	"parcel": {name = "Parcel", kg = 0.3, stuff = "paper", area = 0.012, box = Vector3(0.17, 0.11, 0.13), model = "parcel_fire", grip = Vector3(0, 0.02, 0.05)},
	"strip": {name = "Torn strip", kg = 0.001, stuff = "paper", area = 0.004, box = Vector3(0.036, 0.01, 0.24), model = "leaf", fixed = true},
	"pulp": {name = "Wet pulp", kg = 0.02, stuff = "pulp", area = 0.002, box = Vector3(0.09, 0.03, 0.08), model = "leaf", fixed = true},
	"fire_basket": {name = "Fire basket", kg = 40.0, stuff = "iron", area = 0.1, drum = Vector2(0.08, 2.34), wick = Vector3(0, 2.2, 0), flame = 0.5, big = true, fixed = true, rooted = true},
	"chair": {name = "Chair", kg = 4.0, stuff = "wood", area = 0.2, seat = true, big = true, fixed = true},
}


static func make(id: String) -> Thing:
	var thing := Thing.new()
	thing.set_up(id, ITEMS[id])
	return thing
