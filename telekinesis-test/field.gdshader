// The telekinesis field: no color of its own, it only bends what is behind it.
// Goes on a sphere of radius 1; the scale of the node, or of each sphere in a MultiMesh, sets the size.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;

#include "bend.gdshaderinc"

uniform float strength : hint_range(0.0, 1.0) = 0.0; // fades in and out, set by player.gd
uniform float bend : hint_range(0.0, 0.5) = 0.16; // how far the picture is pushed
uniform float ripples = 16.0;
uniform float speed = 5.0;

varying float across;

void vertex() {
	across = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float r = sqrt(1.0 - facing * facing); // 0 in the middle, 1 at the rim
	// Calm over the item, strongest in the air around it, nothing at the rim so no edge shows.
	float mask = mix(0.25, 1.0, smoothstep(0.2, 0.65, r)) * smoothstep(0.0, 0.5, facing);

	float wobble = sin(NORMAL.x * 7.0 + TIME * 2.3) + sin(NORMAL.y * 9.0 - TIME * 1.7);
	float push = 0.6 * sin(r * ripples - TIME * speed + wobble) - 0.5;

	// Size of the sphere on screen, so the bend looks the same near and far. A big one close by would bend the whole view.
	float size = min(across * PROJECTION_MATRIX[1][1] / max(-VERTEX.z, 0.1) * 0.5, 0.3);
	vec2 offset = vec2(NORMAL.x * VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, -NORMAL.y) * push * bend * size;
	ALBEDO = bent(SCREEN_UV, offset * mask * strength, -VERTEX.z, INV_PROJECTION_MATRIX);
}
