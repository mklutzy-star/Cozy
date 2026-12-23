extends "res://tests/in_town.gd"
## Rule 14: everything in the game has tags, and whatever acts on things looks at those and
## never at a name. This fails if anything has no tag, or one that matter/tags.json doesn't
## know.
##
## godot --headless --fixed-fps 60 --path . -s tests/test_tags.gd

## Where nothing may ask what a thing is called.
const REACTIONS: Array[String] = ["res://matter", "res://weapons"]
## How it would be asked: `thing.id == "jug"`, `piece.model in [...]`, `facts.name`.
const ASKS := "\\b(thing|hit|pot|piece|item|held|on|host|iron|near|one)\\.(id|model|name)\\s*(==|!=|in\\b)|facts\\.name\\s*(==|!=|in\\b)"
## Bodies that nothing lands on: they only hold who walks.
const SOLID := Matter.GROUND | Matter.SMALL | Matter.BIG | Matter.PLAYER


func _initialize() -> void:
	_the_words()
	_what_is_written()
	_no_names()
	await _open_town()
	_the_buildings()
	_everything_solid("in the town")
	print("%d checks, %d failed" % [_checks, _bad])
	quit(1 if _bad else 0)


# --- As it is written -----------------------------------------------------------------------

func _the_words() -> void:
	var seen: Array[String] = []
	var twice: Array[String] = []
	for kind in Tags.KINDS:
		for word: String in Tags.DATA.data[kind]:
			if seen.has(word) or word.contains(" "):
				twice.append(word)
			seen.append(word)
	check(twice.is_empty() and seen.size() > 20, "%d words, each of one kind %s" % [seen.size(), twice])
	var numbers: Array = Tags.DATA.data.numbers.keys() + ["about"]
	var strange: Array[String] = []
	for word in seen:
		for number: String in Tags.DATA.data[Tags.kind_of(word)][word]:
			if not numbers.has(number):
				strange.append("%s %s" % [word, number])
	check(strange.is_empty(), "every number of a word is explained %s" % [strange])
	for word: String in Tags.DATA.data["made of"]:
		if Tags.number([word], "weighs") <= 0.0:
			strange.append(word)
	check(strange.is_empty(), "everything that something can be made of has a weight %s" % [strange])
	for word in seen:
		var chips := Tags.chips([word])
		if chips and not FleckRecipes.ALL.has(chips.get_slice(",", 0)):
			strange.append("%s %s" % [word, chips])
	check(strange.is_empty(), "what flies off it is an effect that there is %s" % [strange])


## The tags of everything that is written down somewhere, by what it is.
func _what_is_written() -> void:
	var items := {}
	for id: String in Items.ITEMS:
		items[id] = (Items.ITEMS[id] as Dictionary).get("tags", [])
	_all_known("items", items)
	var models := {}
	for model: String in Furnishings.DATA.data.models:
		models[model] = (Furnishings.DATA.data.models[model] as Dictionary).get("tags", [])
	_all_known("kinds of furniture", models)
	var paints := (Tags.DATA.data.paints as Dictionary).duplicate()
	paints.erase("about")
	_all_known("paints on buildings", paints)
	var faces := {}
	for building: String in BuildingTags.DATA.data:
		var its: Dictionary = BuildingTags.DATA.data[building]
		for n in (its.tags as Array).size():
			faces["%s, %s" % [building, String.chr(BuildingTags.FIRST_LETTER + n)]] = its.tags[n]
		for n in (its.leaves as Array).size():
			faces["%s, leaf %d" % [building, n]] = its.leaves[n]
	_all_known("kinds of walls, floors, doors and windows", faces)


## Whatever is there from the beginning says what it is made of, and never what state it is
## in: the game changes that by itself.
func _all_known(what: String, all: Dictionary) -> void:
	var wrong: Array[String] = []
	for name: String in all:
		var tags: Array = all[name]
		var strange := tags.filter(func(word: Variant) -> bool: return not word is String or not Tags.kind_of(word as String) in ["made of", "special"])
		if strange or Tags.mostly(tags) == "" or tags.any(func(word: String) -> bool: return tags.count(word) > 1):
			wrong.append("%s %s" % [name, tags])
	check(wrong.is_empty() and not all.is_empty(), "%d %s have their tags %s" % [all.size(), what, wrong])


## Nothing in the code of what acts on things asks for a thing by its name.
func _no_names() -> void:
	var asks := RegEx.create_from_string(ASKS)
	var found: Array[String] = []
	var read := 0
	for folder in REACTIONS:
		for path in _scripts_in(folder):
			read += 1
			for line in FileAccess.get_file_as_string(path).split("\n"):
				if asks.search(line):
					found.append("%s: %s" % [path.get_file(), line.strip_edges()])
	check(read > 8 and found.is_empty(), "in %d scripts nothing asks for a thing by its name %s" % [read, found])


func _scripts_in(folder: String) -> Array[String]:
	var all: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			all.append(folder.path_join(file))
	for under in DirAccess.get_directories_at(folder):
		all.append_array(_scripts_in(folder.path_join(under)))
	return all


# --- In the running game ---------------------------------------------------------------------

## building_tags.json is of the buildings as they are now.
func _the_buildings() -> void:
	var old: Array[String] = []
	var many := 0
	for model_name in BuildingTags.BUILDINGS:
		for body: StaticBody3D in _town.get_node(model_name).find_children("*_solid", "StaticBody3D", true, false):
			many += 1
			var shape := (body.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D).shape as ConcavePolygonShape3D
			var its: Dictionary = BuildingTags.DATA.data.get(String(body.name), {})
			if its.get("is", "") != BuildingTags.stamp(shape.get_faces()):
				old.append(body.name)
	check(many > 0 and old.is_empty(), "the walls and floors of all %d finished buildings have their tags. If not, run tools/tag_buildings.gd: %s" % [many, old])
	var bare: Array[String] = []
	var leaves := 0
	for building in DoorsAndWindows.all:
		for leaf in building.leaves:
			leaves += 1
			if not leaf.tags.has("opens") or Tags.mostly(leaf.tags) == "":
				bare.append("%s: %s %s" % [building.name, leaf.kind, leaf.tags])
	check(leaves > 0 and bare.is_empty(), "%d doors and windows say what they are made of, and that they open %s" % [leaves, bare])


## Every shape that anything can land on, wherever it is from.
func _everything_solid(where: String) -> void:
	var bare := {}
	var many := 0
	for node in root.find_children("*", "CollisionObject3D", true, false):
		var body := node as CollisionObject3D
		if body is Area3D or not body.collision_layer & SOLID:
			continue
		for owner_id in body.get_shape_owners():
			for n in body.shape_owner_get_shape_count(owner_id):
				many += 1
				var holder := body.shape_owner_get_owner(owner_id) as Node3D
				var tags := Matter.current.tags_on({collider = body, shape = body.shape_owner_get_shape_index(owner_id, n), position = holder.global_position, normal = Vector3.UP, face_index = 0})
				if tags.is_empty() or Tags.mostly(tags) == "" or tags.any(func(word: String) -> bool: return Tags.kind_of(word) == ""):
					bare["%s %s" % [_town.get_path_to(body), tags]] = true
	check(many > 0 and bare.is_empty(), "%d solid shapes %s have their tags %s" % [many, where, bare.keys()])
