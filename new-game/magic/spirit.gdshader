shader_type spatial;
render_mode unshaded, depth_draw_always, shadows_disabled;
// A flat, pale figure that appears from the feet up.

uniform float rise = 0.0;
uniform float alpha = 0.62;
varying float high;

void vertex() {
	high = VERTEX.y;
}

void fragment() {
	if (high > rise) {
		discard;
	}
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	vec3 color = edge > 0.62 ? vec3(1.0) : vec3(0.80, 0.87, 0.98);
	color = high > rise - 0.03 ? vec3(1.0) : color;
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
	ALPHA = edge > 0.62 ? min(alpha * 1.4, 1.0) : alpha;
}
