shader_type spatial;
render_mode specular_disabled;
#include "res://magic/fx.gdshaderinc"
// Mud that has been baked to brick, in flat tones on a grid of 2 cm: plates with cracks
// between them, darker where the smoke was. It glows while it is hot, the middle longest.
// UV is in metres from the middle, and COLOR.r is 1 where it is whole and less at its edge.

uniform float hot = 1.0;
uniform float seed = 0.0;
uniform float wide = 1.2;
// The place of the loose tile: its middle, and which way it lies.
uniform vec4 gap = vec4(0.0, 0.0, 1.0, 0.0);
uniform bool has_gap = false;

const vec3 TONES[4] = vec3[4](vec3(0.52, 0.335, 0.255), vec3(0.455, 0.275, 0.205), vec3(0.385, 0.222, 0.165), vec3(0.31, 0.175, 0.13));

void fragment() {
	vec2 at = chunky(UV, vec2(50.0));
	// How whole it is in the middle of this pixel, and not just here.
	vec2 off = at - UV;
	vec2 across = dFdx(UV);
	vec2 down = dFdy(UV);
	float area = across.x * down.y - across.y * down.x;
	vec2 way = abs(area) > 1e-12 ? vec2(off.x * down.y - off.y * down.x, across.x * off.y - across.y * off.x) / area : vec2(0.0);
	float whole = COLOR.r + clamp(dFdx(COLOR.r) * way.x + dFdy(COLOR.r) * way.y, -0.3, 0.3);
	float lumps = noise(at * 7.0 + seed) * 0.6 + noise(at * 18.0 + seed * 1.3) * 0.4;
	if (whole < 0.3 + lumps * 0.3) {
		discard;
	}
	vec2 on = at * 2.6 + seed;
	on += (vec2(noise(on * 1.9), noise(on * 1.9 + 23.0)) - 0.5) * 0.9;
	vec2 cell = floor(on);
	vec2 mine = cell;
	float first = 9.0;
	float second = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 other = cell + vec2(float(x), float(y));
			float far = distance(on, other + 0.15 + 0.7 * vec2(hash(other), hash(other + 17.0)));
			if (far < first) {
				second = first;
				first = far;
				mine = other;
			} else {
				second = min(second, far);
			}
		}
	}
	float smoke = noise(at * 1.7 + seed * 2.1);
	int tone = clamp(int(floor(hash(mine + 5.0) * 1.7 + (1.0 - lumps) * 1.9 + smoothstep(0.55, 0.8, smoke) * 1.2)), 0, 3);
	vec3 color = TONES[tone];
	float crack = second - first;
	if (crack < 0.05 * (0.4 + noise(at * 5.0 + 9.0))) {
		color = vec3(0.17, 0.085, 0.065);
	} else if (whole < 0.62 && lumps < 0.6) {
		color *= 0.8;
	}
	if (has_gap) {
		vec2 from = at - gap.xy;
		vec2 in_it = abs(vec2(dot(from, gap.zw), dot(from, vec2(-gap.w, gap.z))));
		if (in_it.x < 0.15 && in_it.y < 0.235) {
			color = in_it.x > 0.12 || in_it.y > 0.2 ? vec3(0.16, 0.065, 0.05) : vec3(0.29, 0.21, 0.145) * (0.75 + lumps * 0.5);
		}
	}
	float heat = hot * 1.55 - length(at) / wide * 0.75 + (lumps - 0.5) * 0.35 - (1.0 - hot) * 0.25;
	vec3 shine = vec3(0.0);
	if (heat > 0.35 && hot > 0.0) {
		shine = heat > 1.05 ? vec3(1.0, 0.86, 0.50) : (heat > 0.75 ? vec3(0.98, 0.58, 0.20) : (heat > 0.52 ? vec3(0.78, 0.29, 0.10) : vec3(0.40, 0.11, 0.05)));
		color *= heat > 0.52 ? 0.35 : 0.8;
	}
	ALBEDO = for_screen(color);
	EMISSION = for_screen(shine);
	ROUGHNESS = 1.0;
}
