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
	_clear_the_view()
	if name == &"ChurchGrounds":
		Furnishings.hud = get_node("../Hud")
		Furnishings.fit(self)


## Beams, posts and rails right in front of the camera melt away.
func _clear_the_view() -> void:
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(surface) as BaseMaterial3D
			if material and material.resource_name in ["timber", "iron", "gold"]:
				material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				material.distance_fade_min_distance = 0.5
				material.distance_fade_max_distance = 1.3
