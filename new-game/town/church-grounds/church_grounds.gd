extends Node3D
## Hides the rooms of a finished model, here the church grounds or the castle,
## from far away, and makes its doors and windows work.

## Rooms are only drawn from this close, to save work for the tablet.
const ROOMS_SEEN_FROM := 45.0


func _ready() -> void:
	for part: GeometryInstance3D in find_children("*_inside", "GeometryInstance3D", true, false):
		var reach := part.get_aabb().get_longest_axis_size() / 2.0
		part.visibility_range_end = ROOMS_SEEN_FROM + reach
	DoorsAndWindows.fit(self)
