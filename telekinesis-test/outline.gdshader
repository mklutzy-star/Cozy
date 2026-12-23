// A white edge around what the crosshair is on or what is selected: every part drawn again, a bit bigger and inside out.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform float width = 0.003; // part of the distance, so it looks as thick far away as near

void vertex() {
	float away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	// Parts are centred on their own origin, so this moves corners out evenly where normals would tear them open.
	VERTEX += clamp(VERTEX * 200.0, -1.0, 1.0) * away * width;
}

void fragment() {
	ALBEDO = vec3(1.0);
}
