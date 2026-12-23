shader_type spatial;
render_mode specular_disabled;
#include "res://magic/fx.gdshaderinc"
// Soil that is heaped up in a row for crops: flat tones of dark earth, damp in the furrow and
// dry on top, with a straw or a stone in it here and there. It comes up from one end to the
// other. UV is in metres, UV2.x is how far up the heap a place is, and UV2.y how far along.

// How far it has come, from 0 to 1.
uniform float grown = 1.0;
uniform float seed = 0.0;

const vec3 SOIL[5] = vec3[5](vec3(0.42, 0.32, 0.22), vec3(0.33, 0.245, 0.165), vec3(0.255, 0.185, 0.125), vec3(0.185, 0.135, 0.095), vec3(0.125, 0.09, 0.07));

void vertex() {
	float up = clamp(grown * 1.6 - UV2.y * 0.6, 0.0, 1.0);
	VERTEX.y -= (1.0 - up) * 0.16;
}

void fragment() {
	vec2 at = chunky(UV, vec2(30.0));
	float lumps = noise(at * 9.0 + seed) * 0.55 + noise(at * 23.0 + seed * 1.7) * 0.45;
	// Its rim is ragged, and so are both ends.
	if (UV2.x < 0.03 + lumps * 0.34) {
		discard;
	}
	int tone = clamp(int(floor((1.0 - lumps) * 5.5 - 0.4 + (0.55 - UV2.x) * 2.2)), 0, 4);
	vec3 color = SOIL[tone];
	float bit = hash(floor(UV * 30.0) + seed);
	if (bit > 0.985) {
		color = vec3(0.60, 0.51, 0.31);
	} else if (bit < 0.012) {
		color = vec3(0.47, 0.45, 0.42);
	}
	ALBEDO = for_screen(color);
	ROUGHNESS = 1.0;
}
