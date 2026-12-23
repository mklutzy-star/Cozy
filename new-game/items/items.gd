class_name Items
extends RefCounted
## Every item: its real weight, its tags, its shape and how it is held. The tags say what
## it is made of, mostly the first, and what is special about it: see Tags.
## `area` is the face it shows to the wind in square metres. `grip` is the point
## the hand holds. What is `fixed` can't be picked up, and what is `rooted` stands
## fast in the ground. What has a `drag` flutters down, and what `lies` is put down on its
## side. Its `middle` is what one aims at, and `girth` how far that is from its side.
## `pictured` is how it is turned for its picture in the bag, and `drawn_as` how much thicker.

## What the weapons and what goes with them are painted with.
const ARMS := preload("res://weapons/weapons.png")

const ITEMS := {
	"book": {name = "Old book", kg = 0.9, tags = ["leather", "paper"], area = 0.02, box = Vector3(0.22, 0.046, 0.28), grip = Vector3(-0.1, 0.02, 0.07), hold = Vector3(1.3, 0.3, PI), pictured = Vector3(0.95, 0.45, 0),
		about = "Bound in leather, with brass corners. All its pages are empty."},
	"lantern": {name = "Horn lantern", kg = 0.9, tags = ["iron"], area = 0.05, drum = Vector2(0.085, 0.31), wick = Vector3(0, 0.1, 0), sheltered = true, grip = Vector3(0, 0.35, 0),
		about = "Its flame can't be blown out or doused."},
	"candle": {name = "Candle", kg = 0.12, tags = ["tallow"], area = 0.004, drum = Vector2(0.045, 0.12), wick = Vector3(0, 0.13, 0), grip = Vector3(0, 0.01, 0),
		about = "A bare flame. Wind and water put it out."},
	"pail": {name = "Pail", kg = 2.0, tags = ["wood", "iron"], area = 0.08, drum = Vector2(0.145, 0.28), litres = 10.0, water = [0.03, 0.112, 0.25, 0.14], grip = Vector3(0, 0.44, 0), stance = "hang", big = true,
		about = "Holds 10 litres to carry and pour."},
	"jug": {name = "Jug", kg = 1.2, tags = ["clay"], breaks_into = ["shard_1", "shard_2", "shard_3", "shard_4"], area = 0.04, drum = Vector2(0.095, 0.26), litres = 1.5, water = [0.02, 0.075, 0.225, 0.043], grip = Vector3(0.12, 0.19, 0), hold = Vector3(0, 1.57, 0),
		about = "Holds a litre and a half."},
	"besom": {name = "Besom", kg = 1.0, tags = ["wood", "straw"], area = 0.08, hull = true, lies = true, grip = Vector3(0, 0.95, 0), pictured = Vector3(0, 0, -0.6),
		about = "Birch twigs on a hazel stick. The market is swept with it."},
	"plant": {name = "Potted plant", kg = 1.2, tags = ["clay", "soil", "plant"], area = 0.02, drum = Vector2(0.074, 0.125), model = "pot_bloom", soil = 0.5, grip = Vector3(0, 0.07, 0.07),
		about = "Somebody on the market keeps it watered."},
	"shard_1": {name = "Jug piece", kg = 0.3, tags = ["clay"], area = 0.01, hull = true, shard = true, grip = Vector3(0.07, 0.1, 0.05), about = "One piece of a broken jug."},
	"shard_2": {name = "Jug piece", kg = 0.3, tags = ["clay"], area = 0.01, hull = true, shard = true, grip = Vector3(0.07, 0.1, -0.05), about = "One piece of a broken jug."},
	"shard_3": {name = "Jug piece", kg = 0.3, tags = ["clay"], area = 0.01, hull = true, shard = true, grip = Vector3(-0.07, 0.1, -0.05), about = "One piece of a broken jug."},
	"shard_4": {name = "Jug piece", kg = 0.3, tags = ["clay"], area = 0.01, hull = true, shard = true, grip = Vector3(-0.07, 0.1, 0.05), about = "One piece of a broken jug."},
	"leaf": {name = "Dry leaf", kg = 0.001, tags = ["plant"], area = 0.0012, box = Vector3(0.05, 0.01, 0.026), drag = 2.5, fixed = true},
	"fire_basket": {name = "Fire basket", kg = 40.0, tags = ["iron"], area = 0.1, drum = Vector2(0.08, 2.34), wick = Vector3(0, 2.2, 0), flame = 0.5, big = true, fixed = true, rooted = true},
	"chair": {name = "Chair", kg = 4.0, tags = ["wood"], area = 0.2, seat = true, big = true, fixed = true},
	# What each weapon can do is in Weapons.
	"sword": {name = "Sword", kg = 0.9, tags = ["iron", "brass"], area = 0.03, hull = true, lies = true, model = "arms/sword", paint = ARMS, pictured = Vector3(0.78, PI / 2.0, 0), drawn_as = Vector3(1, 1, 1.7),
		about = "An infantry officer's, with the Queen's cypher in its brass hilt."},
	"claymore": {name = "Claymore", kg = 2.5, tags = ["iron", "leather"], area = 0.06, hull = true, lies = true, model = "arms/claymore", paint = ARMS, pictured = Vector3(0.78, PI / 2.0, 0), drawn_as = Vector3(1, 1, 1.4),
		about = "A Highlander's two-handed sword, about three hundred years old."},
	"spear": {name = "Spear", kg = 1.9, tags = ["wood", "iron"], area = 0.06, hull = true, lies = true, model = "arms/spear", paint = ARMS, pictured = Vector3(0.78, PI / 2.0, 0), drawn_as = Vector3(2.2, 1, 2.2),
		about = "A boarding pike off a navy ship."},
	"mace": {name = "Mace", kg = 1.5, tags = ["iron"], area = 0.03, hull = true, lies = true, model = "arms/mace", paint = ARMS, pictured = Vector3(0.78, PI / 2.0, 0), drawn_as = Vector3(1.4, 1, 1.4),
		about = "A serjeant's mace of the old kind, with eight steel flanges."},
	"dagger": {name = "Dagger", kg = 0.35, tags = ["iron", "leather"], area = 0.01, hull = true, lies = true, model = "arms/dagger", paint = ARMS, pictured = Vector3(0.78, PI / 2.0, 0),
		about = "A bowie knife from Sheffield, with a handle of stag horn."},
	"bow": {name = "Bow", kg = 0.6, tags = ["wood", "cloth"], area = 0.03, hull = true, lies = true, model = "arms/bow", paint = ARMS, pictured = Vector3(0.78, PI / 2.0, 0), drawn_as = Vector3(1.8, 1, 1.5),
		about = "A longbow of yew, from a maker in London."},
	"crossbow": {name = "Crossbow", kg = 2.4, tags = ["wood", "iron"], area = 0.05, hull = true, model = "arms/crossbow", paint = ARMS, pictured = Vector3(0.95, 0.7, 0),
		about = "A squire's, for rooks. The lever along the stock pulls the string back."},
	"gun": {name = "Gun", kg = 1.0, holds = 6, tags = ["iron"], area = 0.02, hull = true, lies = true, model = "arms/gun", paint = ARMS, pictured = Vector3(0.2, PI / 2.0 + 0.2, 0),
		about = "The army's revolver of 1887. It holds six, and breaks open to load."},
	"dummy": {name = "Straw man", kg = 30.0, tags = ["straw", "cloth", "wood"], area = 0.5, model = "arms/dummy", paint = ARMS, big = true, fixed = true, rooted = true, middle = Vector3(0, 1.05, 0), girth = 0.17,
		shapes = [[Vector3(0.38, 0.72, 0.28), Vector3(0, 0.96, 0)], [Vector3(0.24, 0.3, 0.24), Vector3(0, 1.45, 0)], [Vector3(1.18, 0.15, 0.15), Vector3(0, 1.17, 0)], [Vector3(0.1, 0.6, 0.1), Vector3(0, 0.3, 0)], [Vector3(0.9, 0.07, 0.09), Vector3(0, 0.035, 0)], [Vector3(0.09, 0.07, 0.9), Vector3(0, 0.035, 0)]]},
	"target": {name = "Target", kg = 25.0, tags = ["straw", "wood"], area = 1.0, model = "arms/target", paint = ARMS, big = true, fixed = true, rooted = true, middle = Vector3(0, 1.06, 0.05), girth = 0.1,
		shapes = [[Vector2(0.58, 0.13), Vector3(0, 1.06, 0.135), Vector3(PI / 2.0 + 0.209, 0, 0)], [Vector3(1.0, 0.1, 0.1), Vector3(0, 0.34, 0.09)], [Vector3(0.07, 0.8, 0.07), Vector3(0, 0.4, 0.86)]]},
}


static func make(id: String) -> Thing:
	var thing := Thing.new()
	thing.set_up(id, ITEMS[id])
	return thing

