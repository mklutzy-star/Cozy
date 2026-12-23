shader_type spatial;
render_mode specular_disabled;
#include "res://magic/fx.gdshaderinc"
// A ball of snow that has rolled over the ground: white and pale blue in flat squares, in
// bands as it was wound up, with bits of grass and earth in it.

uniform float seed = 0.0;
varying vec3 spot;

const vec3 SNOW[4] = vec3[4](vec3(0.98, 0.99, 1.0), vec3(0.88, 0.94, 0.99), vec3(0.76, 0.86, 0.95), vec3(0.62, 0.74, 0.88));

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec3 at = normalize(spot);
	// Round it, in squares: wound round its own middle.
	vec2 on = vec2(atan(at.z, at.x) * 1.6 + at.y * 1.4, at.y * 3.0);
	vec2 square = (floor(on * 9.0) + 0.5) / 9.0;
	float lumps = noise(square * 3.0 + seed) * 0.6 + noise(square * 7.0 + seed * 1.3) * 0.4;
	float seam = abs(fract(square.y * 1.1 + square.x * 0.16) - 0.5);
	int tone = clamp(int(floor((1.0 - lumps) * 4.6 - 0.8)) + (seam < 0.07 ? 1 : 0), 0, 3);
	vec3 color = SNOW[tone];
	float bit = hash(floor(on * 9.0) + seed);
	if (bit > 0.965) {
		color = vec3(0.36, 0.45, 0.22);
	} else if (bit < 0.022) {
		color = vec3(0.36, 0.28, 0.20);
	}
	ALBEDO = for_screen(color * 0.8);
	ROUGHNESS = 1.0;
}

// The same two tones as the detective and the things they carry.
void light() {
	float lit = smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.55, 1.0, lit) / PI;
}
