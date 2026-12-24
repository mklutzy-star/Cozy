extends Node3D
## Hides the rooms of a finished model, here the church grounds or the castle,
## from far away, and makes its doors and windows work.

## Rooms are only drawn from this close, to save work for the tablet. From there on the glass
## in the windows is solid: `solid_from` in town/glass.gdshader. What is seen of them through
## an open door is plain from there, and nothing at all beyond the second distance.
const ROOMS_SEEN_FROM := 38.0
const PLAINLY_SEEN_FROM := 110.0
## The paints of beams, posts and rails. They melt away in front of the camera, and hide nothing.
const THIN := ["timber", "iron", "gold", "seawood", "whitewood"]


func _ready() -> void:
	BehindWalls.fit(self, THIN)
	for part: MeshInstance3D in find_children("*_inside", "MeshInstance3D", true, false):
		var reach := part.get_aabb().get_longest_axis_size() / 2.0
		part.visibility_range_end = ROOMS_SEEN_FROM + reach
		if not String(part.name).ends_with("_leaves_inside"):
			InOne.show_from_afar(part, PLAINLY_SEEN_FROM + reach)
	DoorsAndWindows.fit(self)
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and part.mesh.get_surface_count() > 1:
			InOne.cast_shadow(part)
	_clear_the_view()
	if Furnishings.PLACES.has(name):
		Furnishings.hud = get_node("../Hud")
		Furnishings.fit(self)


## Beams, posts and rails right in front of the camera melt away.
func _clear_the_view() -> void:
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(surface) as BaseMaterial3D
			if material and material.resource_name in THIN:
				material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				material.distance_fade_min_distance = 0.5
				material.distance_fade_max_distance = 1.3
