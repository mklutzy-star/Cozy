shader_type spatial;
render_mode cull_back, unshaded, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// Clear ice round something. Each of its faces is one flat tone, by which way it looks, with
// white edges, frost in patches on top, and bubbles. As it melts it draws in and the icicles
// under it get shorter.
// UV is in metres. COLOR says how many metres a place is from each edge of a face, and has a
// number of the face's own. UV2 is for icicles: how long one is, and how far down it a corner is.

uniform float melted = 0.0;
uniform float seed = 0.0;

varying vec3 faces;

void vertex() {
	faces = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	VERTEX.y += UV2.x * UV2.y * clamp(melted * 1.3, 0.0, 1.0);
	VERTEX -= NORMAL * 0.045 * melted * (1.0 - UV2.y);
}

void fragment() {
	vec2 at = chunky(UV, vec2(50.0));
	float lumps = noise(at * 9.0 + seed);
	// Lit from above and a little from one side.
	float light = faces.y * 0.55 + dot(faces.xz, vec2(0.36, 0.26)) + 0.42 + (COLOR.a - 0.5) * 0.55;
	vec3 color = light > 0.8 ? vec3(0.90, 0.98, 1.0) : (light > 0.5 ? vec3(0.62, 0.87, 1.0) : (light > 0.2 ? vec3(0.36, 0.70, 0.96) : vec3(0.17, 0.47, 0.82)));
	float hides = light > 0.8 ? 0.6 : (light > 0.5 ? 0.4 : 0.36);
	// A gleam goes across some of its faces.
	if (UV2.x == 0.0 && COLOR.a > 0.62 && fract((at.x + at.y) * 3.0 + COLOR.a * 7.0) > 0.8) {
		color = vec3(0.96, 1.0, 1.0);
		hides = 0.7;
	}
	if (faces.y > 0.25 && lumps > 0.52) {
		// Frost lies on it.
		color = vec3(0.97, 1.0, 1.0);
		hides = 0.85;
	}
	vec2 cell = floor(at * 14.0 + seed);
	if (UV2.x == 0.0 && hash(cell + 5.0) > 0.88) {
		color = vec3(0.96, 1.0, 1.0);
		hides = 0.75;
	}
	float edge = min(COLOR.r, min(COLOR.g, COLOR.b));
	if (UV2.x == 0.0 && edge < 0.0045 && COLOR.a > 0.35 || UV2.y > 0.8) {
		color = vec3(0.98, 1.0, 1.0);
		hides = 0.85;
	}
	ALBEDO = for_screen(color);
	ALPHA = hides * (1.0 - 0.35 * melted);
}
