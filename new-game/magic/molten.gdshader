shader_type spatial;
render_mode specular_disabled;
#include "res://magic/fx.gdshaderinc"
// Rock that has just melted: a dark crust with cracks in it that glow, and go dark as it
// cools. UV is in metres.

// 1 when it lands, 0 when it is cold.
uniform float hot = 1.0;
uniform float seed = 0.0;

void fragment() {
	vec2 at = chunky(UV, vec2(26.0)) * 3.4 + seed;
	at += (vec2(noise(at * 1.7), noise(at * 1.7 + 31.0)) - 0.5) * 0.7;
	// How near the edge between the two nearest plates of crust.
	vec2 cell = floor(at);
	float first = 9.0;
	float second = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 other = cell + vec2(float(x), float(y));
			float far = distance(at, other + 0.15 + 0.7 * vec2(hash(other), hash(other + 17.0)));
			second = far < first ? first : min(second, far);
			first = min(first, far);
		}
	}
	float crack = second - first;
	float beat = 0.5 + 0.5 * sin(stepped(TIME, 8.0) * 1.6 + noise(at * 0.8) * 9.0);
	float glow = hot * (0.34 + 0.07 * beat) - crack;
	float lumps = noise(at * 3.1);
	// The plates of its crust: black, a little lighter in the middle, with a dark seam between.
	vec3 crust = lumps > 0.64 ? vec3(0.235, 0.225, 0.235) : (lumps > 0.38 ? vec3(0.175, 0.165, 0.175) : vec3(0.125, 0.115, 0.125));
	crust = crack < 0.07 ? vec3(0.07, 0.062, 0.07) : (crack > 0.42 && lumps > 0.5 ? vec3(0.30, 0.29, 0.295) : crust);
	vec3 shine = vec3(0.0);
	if (glow > 0.0) {
		float heat = glow * 3.2 + hot * 0.35;
		shine = heat > 1.05 ? vec3(1.0, 0.92, 0.55) : (heat > 0.75 ? vec3(1.0, 0.68, 0.22) : (heat > 0.42 ? vec3(0.95, 0.38, 0.10) : vec3(0.62, 0.16, 0.07)));
		crust *= 0.2;
	}
	ALBEDO = for_screen(crust);
	EMISSION = for_screen(shine);
	ROUGHNESS = 1.0;
}
