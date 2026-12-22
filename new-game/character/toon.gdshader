shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Flat two-tone shading, like a PlayStation 2 anime character.

uniform sampler2D face : filter_linear, repeat_disable, hint_default_transparent;
uniform bool has_face = false;
uniform float shadow_depth = 0.75;
// Keeps pale skin and shirts from washing out under the bright sky.
uniform float brightness = 0.8;
// For the coat only: `stride` pulls its hem after whichever leg is forward.
uniform float stride = 0.0;
uniform float flap = 0.0;
uniform float hem_start = -10.0;

varying vec3 local;
varying vec3 tint;

void vertex() {
	local = VERTEX;
	float hang = max(hem_start - VERTEX.y, 0.0);
	VERTEX.z -= clamp(VERTEX.x * 9.0, -1.0, 1.0) * stride * hang;
	VERTEX.z += flap * hang * (0.8 + 0.2 * sin(TIME * 9.0 + VERTEX.x * 12.0));
	tint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		tint = pow(tint, vec3(2.2));
	}
}

void fragment() {
	ALBEDO = tint;
	if (has_face && local.z < -0.02) {
		// The face is painted on from the front.
		vec4 paint = texture(face, vec2(local.x / 0.22 + 0.5, 1.0 - (local.y - 0.04) / 0.22));
		vec3 color = OUTPUT_IS_SRGB ? paint.rgb : pow(paint.rgb, vec3(2.2));
		ALBEDO = mix(tint, color, paint.a);
	}
	ALBEDO *= brightness;
	ROUGHNESS = 1.0;
}

void light() {
	float lit = smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(1.0 - shadow_depth, 1.0, lit) / PI;
}
