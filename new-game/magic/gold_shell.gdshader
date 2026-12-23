shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://magic/fx.gdshaderinc"
// A coat of gold frost over a shape, in pixels of 2 cm and flat tones by how each side of it
// faces the sun: gold in the light, brown in the shade, with single crystals that catch the
// light as one walks by. It grows from the ground up with a ragged edge, white where it is
// still coming.

uniform float seed = 0.0;
uniform float grown = 1.0;
uniform float thick = 0.014;
uniform vec3 middle = vec3(0.0);
uniform float low = 0.0;
uniform float tall = 1.7;

const vec3 GOLD[5] = vec3[5](vec3(1.0, 0.95, 0.72), vec3(0.98, 0.83, 0.42), vec3(0.86, 0.64, 0.24), vec3(0.64, 0.43, 0.15), vec3(0.43, 0.27, 0.11));

varying vec3 spot;

void vertex() {
	spot = VERTEX;
	// Its normals can point either way, so it goes out from the middle where they don't.
	VERTEX += NORMAL * (dot(NORMAL, VERTEX - middle) < 0.0 && length(VERTEX - middle) < 0.4 ? -thick : thick);
}

void fragment() {
	vec3 cell = (floor(spot * 50.0) + 0.5) / 50.0;
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	face *= dot(face, VIEW) < 0.0 ? -1.0 : 1.0;
	vec3 out_from = (INV_VIEW_MATRIX * vec4(face, 0.0)).xyz;
	vec3 way = abs(out_from);
	vec2 at = way.y > max(way.x, way.z) ? cell.xz : (way.x > way.z ? cell.zy + 5.0 : cell.xy + 9.0);
	float lumps = noise(at * 9.0 + seed) * 0.6 + noise(at * 24.0 + seed) * 0.4;
	float high = (cell.y - low) / tall;
	float edge = grown * 1.25 - high - lumps * 0.22;
	if (edge < 0.0 || grown <= 0.0) {
		discard;
	}
	float grain = hash(at * 50.0 + seed);
	float turned = dot(out_from, normalize(vec3(0.45, 0.8, 0.4))) * 0.5 + 0.5;
	float tone = 3.9 - turned * 3.4 + (0.5 - lumps) * 1.6;
	vec3 color = GOLD[int(clamp(floor(tone), 0.0, 4.0))];
	// Needles of frost stand off here and there, pale, and hollows between them.
	if (grain > 0.86) {
		color = GOLD[int(clamp(floor(tone) - 1.0, 0.0, 4.0))];
	} else if (lumps < 0.28) {
		color = GOLD[int(clamp(floor(tone) + 1.0, 0.0, 4.0))];
	}
	if (grain > 0.965 && fract(stepped(TIME, 8.0) * 0.4 + grain * 70.0 + dot(VIEW, vec3(3.0))) > 0.75) {
		color = vec3(1.25, 1.2, 1.0);
	}
	if (edge < 0.09 && grown < 1.0) {
		color = vec3(1.2, 1.15, 0.95);
	}
	ALBEDO = for_screen(color) * 0.62;
	EMISSION = for_screen(color) * 0.12;
	NORMAL = face;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.55, 1.0, smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION) / PI;
}
