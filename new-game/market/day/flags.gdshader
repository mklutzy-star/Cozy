shader_type spatial;
// Flags and ribbons that stir in the wind. UV2.x is how loose a corner hangs: 0 where it
// is sewn on, 1 at its tip.
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform sampler2D picture : source_color, filter_nearest_mipmap, repeat_disable;
uniform float wind = 0.09;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = 0.6 + 0.4 * sin(TIME * 0.6 + at.x * 0.09);
	float sway = sin(TIME * 2.6 + at.x * 1.3 + at.z * 0.9) + 0.4 * sin(TIME * 6.1 + at.x * 3.1);
	VERTEX += vec3(0.7, 0.12, 0.7) * sway * gust * wind * UV2.x;
}

void fragment() {
	ALBEDO = texture(picture, UV).rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	// Thin cloth lets some of the light through.
	BACKLIGHT = ALBEDO * 0.35;
}
