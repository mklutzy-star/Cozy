shader_type spatial;
render_mode cull_back, specular_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// Glass that was sand a moment ago. It is drawn in pixels of 4 cm and a few flat tones:
// clear in the middle, green where it is thick, with bubbles in it, and bands of light that
// move over it as one walks by. It glows until it is cold, its foot longest. UV is in
// metres from the middle of its foot, and COLOR.r is 1 at its edge.

uniform float hot = 1.0;
uniform float seed = 0.0;
uniform float tall = 1.75;

void fragment() {
	vec2 at = chunky(UV, vec2(25.0));
	float lumps = noise(at * 2.1 + seed) * 0.65 + noise(at * 6.0 + seed) * 0.35;
	bool is_edge = COLOR.r > 0.5;
	// Runs and streaks, as it came down while it was soft.
	float runs = noise(vec2(at.x * 7.0 + seed, at.y * 0.9));
	vec3 color = lumps > 0.56 ? vec3(0.77, 0.94, 0.88) : vec3(0.62, 0.85, 0.79);
	float hides = lumps > 0.56 ? 0.24 : 0.17;
	if (runs > 0.68) {
		color = vec3(0.86, 0.98, 0.94);
		hides = 0.34;
	}
	// The foot has sand in it that never melted.
	float foot = 0.24 + (noise(vec2(at.x * 5.0, seed)) - 0.5) * 0.22;
	if (at.y < foot) {
		float share = at.y / foot;
		color = lumps > 0.5 ? vec3(0.66, 0.72, 0.52) : vec3(0.52, 0.62, 0.46);
		hides = share < 0.45 ? 0.95 : (share < 0.75 ? 0.72 : 0.48);
	}
	// Bubbles, one here and one there.
	vec2 cell = floor(at / 0.2 + seed);
	vec2 middle = (cell - seed + 0.25 + 0.5 * vec2(hash(cell + 3.0), hash(cell + 9.0))) * 0.2;
	float size = 0.02 + 0.035 * hash(cell + 21.0);
	vec2 off = at - middle;
	if (hash(cell + 13.0) > 0.52 && length(off) < size + 0.02) {
		color = off.x + off.y > 0.01 ? vec3(0.96, 1.0, 0.98) : vec3(0.40, 0.68, 0.61);
		hides = length(off) > size - 0.012 ? 0.62 : 0.2;
	}
	// The sky in it, in two slanting bands that go along with whoever looks.
	vec3 across = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	float slides = dot(VIEW, across) * 1.3;
	float band = fract((at.x + at.y * 0.55) * 0.42 + slides + 0.2 * noise(at * 1.3 + seed));
	if (at.y > foot && (band < 0.10 || band > 0.16 && band < 0.19)) {
		color = vec3(0.97, 1.0, 0.99);
		hides = max(hides, 0.46);
	}
	if (is_edge) {
		color = lumps > 0.5 ? vec3(0.80, 0.98, 0.91) : vec3(0.36, 0.66, 0.57);
		hides = 0.9;
	}
	float heat = hot * 1.7 - at.y / tall * 0.55 + (lumps - 0.5) * 0.5 - 0.2;
	vec3 shine = color * 0.16;
	if (heat > 0.18 && hot > 0.0) {
		shine = heat > 1.05 ? vec3(1.0, 0.92, 0.62) : (heat > 0.72 ? vec3(1.0, 0.66, 0.24) : (heat > 0.44 ? vec3(0.93, 0.38, 0.12) : vec3(0.55, 0.18, 0.09)));
		color *= 0.25;
		hides = max(hides, heat > 0.72 ? 0.92 : (heat > 0.44 ? 0.72 : 0.42));
	}
	ALBEDO = for_screen(color);
	EMISSION = for_screen(shine);
	ALPHA = hides;
	ROUGHNESS = 1.0;
}
