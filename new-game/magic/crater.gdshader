shader_type spatial;
render_mode specular_disabled;
#include "res://magic/fx.gdshaderinc"
// A hole that a blast has torn in the ground: earth in flat tones, black in the middle, with
// embers in its cracks for as long as it smoulders. Its rim ends in single pixels on the
// ground beside it. UV is in metres from the middle, and UV2.x is 1 for a clod.

uniform float wide = 0.75;
// 1 when it has just been torn open, 0 when it is cold.
uniform float hot = 1.0;
uniform float seed = 0.0;
// 1 where the ground is stone.
uniform float stony = 0.0;

const vec3 SOIL[4] = vec3[4](vec3(0.36, 0.30, 0.23), vec3(0.29, 0.24, 0.18), vec3(0.22, 0.18, 0.14), vec3(0.16, 0.13, 0.10));
const vec3 STONE[4] = vec3[4](vec3(0.52, 0.49, 0.45), vec3(0.42, 0.39, 0.36), vec3(0.33, 0.30, 0.28), vec3(0.24, 0.215, 0.20));

void fragment() {
	vec2 at = chunky(UV, vec2(25.0));
	float far = length(at) / wide;
	float lumps = noise(at * 7.0 + seed) * 0.6 + noise(at * 19.0 + seed * 1.7) * 0.4;
	bool is_clod = UV2.x > 0.5;
	// Rays of soil that was thrown out, longer here and shorter there.
	float thrown = noise(vec2(atan(at.y, at.x) * 3.2 + seed, seed)) * 0.6 + lumps * 0.5;
	if (!is_clod && far > 1.04 + thrown * 0.42) {
		discard;
	}
	int tone = clamp(int(floor((1.0 - lumps) * 5.0 - 0.6)), 0, 3);
	vec3 color = mix(SOIL[tone], STONE[tone], stony * step(0.42, lumps));
	// Burnt black in the middle, and in streaks out to the rim.
	float black = 1.12 - far + (lumps - 0.5) * 0.7;
	if (!is_clod) {
		color = black > 0.62 ? vec3(0.085, 0.07, 0.065) : (black > 0.36 ? color * 0.52 : (black > 0.2 ? color * 0.78 : color));
	}
	// Embers, in the cracks between the lumps, and only here and there.
	float crack = abs(noise(at * 9.0 + seed * 2.3) - 0.5);
	float here = smoothstep(0.42, 0.66, noise(at * 3.1 + seed * 0.7));
	float beat = 0.5 + 0.5 * sin(stepped(TIME, 6.0) * 2.1 + noise(at * 3.0) * 12.0);
	float ember = hot * here * (0.12 + 0.03 * beat) - crack - max(far - 0.72, 0.0) * 0.3;
	vec3 shine = vec3(0.0);
	if (ember > 0.0 && hot > 0.0) {
		shine = ember > 0.075 ? vec3(1.0, 0.78, 0.30) : (ember > 0.04 ? vec3(0.96, 0.42, 0.13) : vec3(0.60, 0.17, 0.08));
		color *= 0.3;
	}
	ALBEDO = for_screen(color);
	EMISSION = for_screen(shine);
	ROUGHNESS = 1.0;
}
