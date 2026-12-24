class_name BuildingTags
extends RefCounted
## What the walls, floors, roofs, doors and windows of the finished buildings are made of.
## Each building is solid as one shape with a few thousand faces, and building_tags.json has
## the tags of every face: `tags` lists what there is in that building, and `of` has one
## letter for each face, A for the first of them. `leaves` has the doors and windows, in the
## order of the building's own list. tools/tag_buildings.gd works it out from the paint on
## the model.

const DATA := preload("res://town/building_tags.json")
const FIRST_LETTER := 65
## Every finished building, by its name in the game's scene.
const BUILDINGS: Array[String] = ["Town", "ChurchGrounds", "Castle", "DetectivesHouse", "Guildhall", "Inn", "WatchHouse",
		"DrapersHouse", "GoldsmithsHouse", "ApothecarysHouse", "Bakery", "HarbourOffice", "GreatWarehouse", "FishHall"]


## The tags of one face of a building's solid shape. Empty if the building has none yet.
static func of_face(building: String, face: int) -> Array:
	var its: Dictionary = DATA.data.get(building, {})
	if its.is_empty():
		return []
	var letters: String = its.of
	return its.tags[letters.unicode_at(clampi(face, 0, letters.length() - 1)) - FIRST_LETTER]


## The tags of a building's nth door or window: what it is made of, and that it opens. A
## bookcase that is one is hidden as well.
static func of_leaf(building: String, nth: int, kind: String) -> Array:
	var its: Array = DATA.data.get(building + "_solid", {}).get("leaves", [])
	return (its[nth] as Array if nth < its.size() else []) + (["opens", "hidden"] if kind == "shelf" else ["opens"])


## What a solid shape is known by: how many faces it has, and where they lie. It is another
## one as soon as the building changes.
static func stamp(faces: PackedVector3Array) -> String:
	var sum := Vector3.ZERO
	for point in faces:
		sum += point
	@warning_ignore("integer_division")
	return "%d faces, %.0f %.0f %.0f" % [faces.size() / 3, sum.x, sum.y, sum.z]
