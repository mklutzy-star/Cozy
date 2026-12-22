shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D leaf_cards : filter_linear_mipmap, repeat_disable;

varying vec3 tint;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.3 + world.x * 0.4 + world.z * 0.3) * 0.02 * VERTEX.y;
	tint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		tint = pow(tint, vec3(2.2));
	}
}

void fragment() {
	vec4 leaf = texture(leaf_cards, UV);
	// Leaves are lit as part of the whole crown, whichever way each card faces.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = tint * (0.6 + leaf.r * 0.65);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 1.0;
}
