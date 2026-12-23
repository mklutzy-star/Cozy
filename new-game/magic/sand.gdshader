shader_type spatial;
render_mode specular_disabled;
#include "res://magic/fx.gdshaderinc"
// Sand that lies in a heap: flat tones in small squares, lighter on the side of the sun. On a
// dune, ripples lie across the wind, each with a light side and a dark one, and on its steep
// side the sand has run down in streaks. UV is in metres, and UV2.x is how steep it is there.

uniform vec3 tones[6];
uniform float seed = 0.0;
// Which way the wind goes, and whether it has made ripples.
uniform vec2 along = vec2(1.0, 0.0);
uniform float ripples = 1.0;

const float SQUARES = 34.0;
const vec3 SUN = vec3(0.55, 0.78, 0.30);

varying vec3 faces;

void vertex() {
	faces = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec2 at = (floor(UV * SQUARES) + 0.5) / SQUARES;
	float grain = hash(floor(UV * SQUARES) + seed);
	float rough = noise(at * 5.0 + seed);
	// How dark it is, in tones.
	float tone = 2.1 - dot(normalize(faces), SUN) * 1.5 + (rough - 0.5) * 0.7 + (grain > 0.86 ? 0.7 : grain < 0.12 ? -0.7 : 0.0);
	float down = dot(at, along);
	float across = dot(at, vec2(-along.y, along.x));
	if (ripples > 0.0) {
		float wave = sin((down + noise(at * vec2(2.2, 2.2) + seed) * 0.16) * 42.0 + sin(across * 3.0 + seed) * 0.8);
		float flat_side = 1.0 - smoothstep(0.15, 0.5, UV2.x);
		tone += (wave > 0.45 ? -0.8 : wave < -0.45 ? 0.75 : 0.0) * flat_side * (rough > 0.2 ? 1.0 : 0.0);
		// Tongues of sand that have run down behind the crest.
		float runs = noise(vec2(across * 9.0 + seed, down * 1.6));
		tone += (runs > 0.6 ? 0.6 : runs < 0.36 ? -0.4 : 0.0) * (1.0 - flat_side) + 0.6 * (1.0 - flat_side);
	}
	ALBEDO = for_screen(tones[clamp(int(floor(tone + 0.5)), 1, 4)]) * vec3(0.575, 0.575, 0.625);
	ROUGHNESS = 1.0;
}

// Its own tones say where the sun is. The light only says what is in the shade.
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.5, 1.0, smoothstep(-0.1, 0.0, dot(NORMAL, LIGHT)) * ATTENUATION) / PI;
}
