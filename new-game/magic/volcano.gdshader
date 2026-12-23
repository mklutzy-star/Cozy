shader_type spatial;
render_mode specular_disabled;
#include "res://magic/fx.gdshaderinc"
// A small cone of lumps that have stuck together. Its crust is dark, and lava runs down it in
// three or four streams from the mouth, which is full of it. UV.x is 1 in the mouth.

// 1 while it goes on, and 0 when it is cold.
uniform float hot = 1.0;
uniform float seed = 0.0;
// How tall it is, in metres.
uniform float tall = 1.0;

varying vec3 place;

void vertex() {
	place = VERTEX;
}

vec3 glowing(float heat) {
	return heat > 0.82 ? vec3(1.0, 0.93, 0.6) : (heat > 0.6 ? vec3(1.0, 0.70, 0.24) : (heat > 0.34 ? vec3(0.95, 0.38, 0.10) : vec3(0.60, 0.15, 0.07)));
}

void fragment() {
	vec3 at = (floor(place * 26.0) + 0.5) / 26.0;
	// What it has thrown out lies on it in flat lumps that have stuck to each other. Each has
	// a light upper side, and a dark seam under it.
	float round_it = atan(at.z, at.x);
	vec2 on_it = vec2(round_it * 2.3 + seed, at.y * 7.5);
	on_it.y += 1.7 * noise(vec2(at.x, at.z) * 2.6 + seed) + 0.5 * noise(vec2(at.x + at.y, at.z - at.y) * 7.0);
	on_it.x += 0.5 * mod(floor(on_it.y), 2.0) + 0.45 * noise(on_it * 0.9);
	vec2 cell = floor(on_it);
	vec2 in_it = on_it - cell;
	float own = hash(cell + seed);
	float lumps = 0.5 * own + 0.5 * noise(on_it * 2.6 + seed);
	float under = smoothstep(0.0, 0.34, in_it.y - 0.16 * sin(in_it.x * PI)) * smoothstep(0.0, 0.16, min(in_it.x, 1.0 - in_it.x) + 0.1);
	float light = under * (0.45 + 0.55 * in_it.y) * (0.6 + 0.5 * own) + 0.22 * (noise(on_it * 5.0) - 0.5);
	vec3 crust = light > 0.70 ? vec3(0.33, 0.30, 0.295) : (light > 0.48 ? vec3(0.235, 0.215, 0.215) : (light > 0.26 ? vec3(0.165, 0.15, 0.155) : vec3(0.085, 0.075, 0.085)));
	float heat = 0.0;
	float time = stepped(TIME, 10.0);
	if (UV.x > 0.5) {
		// It boils in there.
		heat = 0.62 + 0.38 * noise(at.xz * 16.0 + vec2(time * 1.3, -time * 0.9));
	} else {
		float up = clamp(at.y / tall, 0.0, 1.0);
		float turn = atan(at.z, at.x);
		float out_by = length(at.xz);
		for (int n = 0; n < 4; n++) {
			float k = float(n);
			float ends = 0.35 * hash(vec2(k, seed));
			float winds = (noise(vec2(at.y * 3.6 + k * 7.0, seed)) - 0.5) * 1.1;
			float off = abs(mod(turn - k * 1.65 - seed - winds + PI, TAU) - PI) * out_by;
			float wide = 0.03 + 0.045 * noise(vec2(at.y * 6.0 + k * 13.0, seed + 4.0)) + 0.02 * up;
			if (off < wide * 1.7 && up > ends) {
				float runs = noise(vec2(k * 9.0, (at.y + time * 0.32) * 8.0));
				float its = (off < wide ? 0.42 + 0.55 * runs : 0.2) * smoothstep(ends, ends + 0.2, up);
				heat = max(heat, its);
			}
		}
		// The cracks between the lumps glow too, the higher the more.
		heat = max(heat, lumps < 0.24 + 0.12 * up ? 0.18 + 0.3 * up : 0.0);
		// The rim is hot from what splashes on it.
		heat = max(heat, up > 0.93 && lumps < 0.56 ? 0.55 : 0.0);
	}
	heat *= hot;
	bool glows = heat > 0.12;
	ALBEDO = for_screen(glows ? crust * 0.25 : crust);
	EMISSION = glows ? for_screen(glowing(heat)) : vec3(0.0);
	ROUGHNESS = 1.0;
}
