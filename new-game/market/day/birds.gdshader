shader_type spatial;
// Birds whose wings fold, beat and glide. UV2.x is how far out on a wing a corner is: 0 on
// the body, 1 at the tip. The custom numbers of each bird are how far its wings are open,
// how hard they beat, when they beat, and how low its head is. A bird that is drawn by
// itself has them in `pose`.
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform sampler2D picture : source_color, filter_nearest_mipmap, repeat_disable;
uniform float beats = 21.0;
uniform vec4 pose = vec4(0.0);

void vertex() {
	vec4 now = INSTANCE_CUSTOM + pose;
	float wing = UV2.x;
	float side = sign(VERTEX.x);
	if (wing > 0.0) {
		float flap = (0.16 + 0.95 * sin(TIME * beats + now.z) * now.y) * (0.45 + 0.55 * wing);
		float out_to = abs(VERTEX.x);
		vec3 spread = vec3(side * out_to * cos(flap), VERTEX.y + out_to * sin(flap), VERTEX.z);
		vec3 folded = vec3(side * (0.050 + 0.018 * wing), VERTEX.y - 0.012 - 0.03 * wing, VERTEX.z * 0.62 - 0.135 * wing);
		VERTEX = mix(folded, spread, now.x);
	} else if (VERTEX.z > 0.05 && VERTEX.y > 0.1) {
		// The neck goes down to a crumb and up again.
		float peck = now.w * smoothstep(0.2, 0.9, sin(TIME * 5.0 + now.z) * 0.5 + 0.5);
		VERTEX.y -= peck * (VERTEX.y - 0.1) * 1.5;
		VERTEX.z += peck * (VERTEX.y - 0.02) * 0.5;
	}
}

void fragment() {
	ALBEDO = texture(picture, UV).rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
}
