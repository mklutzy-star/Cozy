extends Node3D
## The church, the three houses, the orphanage and their yard.

## Rooms are only drawn from this close, to save work for the tablet.
const ROOMS_SEEN_FROM := 45.0


func _ready() -> void:
	for part: GeometryInstance3D in find_children("*_inside", "GeometryInstance3D", true, false):
		var reach := part.get_aabb().get_longest_axis_size() / 2.0
		part.visibility_range_end = ROOMS_SEEN_FROM + reach
