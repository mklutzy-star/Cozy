// The line that orbiting items follow: dashes, or a whole line when the orbit is selected.
// Drawn after the fields (it has ALPHA and a higher render priority), so they don't bend it.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;

uniform float width = 0.002; // part of the distance, so it looks as thick far away as near
uniform float dashes = 40.0; // 0 for a whole line

varying vec3 here;

void vertex() {
	here = VERTEX;
	float away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * away * width / length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	if (dashes > 0.0 && fract(atan(here.x, here.z) / TAU * dashes) > 0.5) {
		discard;
	}
	ALBEDO = vec3(1.0);
	ALPHA = 1.0;
}
