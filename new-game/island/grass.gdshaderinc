// The grass of the island. In grass_open.gdshader none of it grows where a hole is.
#ifdef OPEN
#include "res://island/holes.gdshaderinc"
#endif

varying vec3 tint;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Shrinks into the ground before its square stops being drawn.
	float fade = 1.0 - smoothstep(26.0, 40.0, distance(world.xz, CAMERA_POSITION_WORLD.xz));
	float sway = sin(TIME * 1.7 + world.x * 0.35 + world.z * 0.2) + 0.5 * sin(TIME * 3.1 + world.z);
#ifdef OPEN
	fade *= smoothstep(1.1, 1.3, hole_at(MODEL_MATRIX[3].xz));
#endif
	VERTEX *= fade;
	VERTEX.xz += vec2(0.05, 0.02) * sway * UV.y * fade;
	tint = COLOR.rgb * mix(0.72, 1.18, UV.y);
	if (!OUTPUT_IS_SRGB) {
		tint = pow(tint, vec3(2.2));
	}
}

void fragment() {
	// Lit like the ground beneath it, on both faces.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = tint;
	ROUGHNESS = 1.0;
}
