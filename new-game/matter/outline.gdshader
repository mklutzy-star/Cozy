shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// Draws the back of a slightly swollen copy, which shows as a line round the edge.

void vertex() {
	float away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * 0.0035 * clamp(away, 0.8, 5.0);
}

void fragment() {
	ALBEDO = vec3(1.0, 0.93, 0.62);
}
