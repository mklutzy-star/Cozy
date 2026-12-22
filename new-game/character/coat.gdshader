shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Tweed cloth. `stride` pulls the coat's hem after whichever leg is forward.

uniform float stride = 0.0;
uniform float flap = 0.0;
uniform float hem_start = -0.02;

varying vec3 local;
varying vec3 tint;

void vertex() {
	local = VERTEX;
	float hang = max(hem_start - VERTEX.y, 0.0);
	VERTEX.z -= clamp(VERTEX.x * 7.0, -1.0, 1.0) * stride * hang;
	VERTEX.z += flap * hang * (0.7 + 0.3 * sin(TIME * 9.0 + VERTEX.x * 12.0));
	tint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		tint = pow(tint, vec3(2.2));
	}
}

void fragment() {
	float around = atan(local.x, local.z);
	float lines = max(smoothstep(0.93, 0.98, cos(around * 14.0)), smoothstep(0.93, 0.98, cos(local.y * 52.0)));
	ALBEDO = tint * (1.0 + lines * 0.28);
	ROUGHNESS = 1.0;
}
