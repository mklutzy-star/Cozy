shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://magic/fx.gdshaderinc"
// The vent of a geyser, in pixels of 2.5 cm and flat tones: a ring of wet stones, the dark
// hole between them, and the water in it, which swells up in a dome before each burst and
// has a white rim where the light comes through. UV2.x says which of the three it is.

// From light to dark, as FleckRecipes has them.
uniform vec3 stone_tones[6];
uniform vec3 water_tones[6];
uniform float seed = 0.0;
// How far the dome is up, from 0 to 1.
uniform float swells = 0.0;

varying flat float part;
varying vec3 spot;

void vertex() {
	part = UV2.x;
	if (part > 1.5) {
		float up = swells * swells * (3.0 - 2.0 * swells);
		float wobbles = 1.0 + 0.05 * sin(TIME * 21.0 + VERTEX.y * 7.0) * swells;
		VERTEX = vec3(VERTEX.x * wobbles, 0.03 + VERTEX.y * (0.03 + 0.42 * up), VERTEX.z * wobbles);
	}
	spot = VERTEX;
}

void fragment() {
	vec3 cell = (floor(spot * 40.0) + 0.5) / 40.0;
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	face *= dot(face, VIEW) < 0.0 ? -1.0 : 1.0;
	vec3 out_from = (INV_VIEW_MATRIX * vec4(face, 0.0)).xyz;
	float turned = dot(out_from, normalize(vec3(0.45, 0.8, 0.4))) * 0.5 + 0.5;
	vec3 color;
	float shines = 0.0;
	if (part < 0.5) {
		float lumps = noise(cell.xz * 11.0 + cell.y * 5.0 + seed);
		float tone = 4.6 - turned * 3.6 + (0.5 - lumps) * 2.2;
		// Wet and dark towards the water.
		tone += smoothstep(0.42, 0.30, length(cell.xz)) * 1.4;
		color = stone_tones[int(clamp(floor(tone), 0.0, 5.0))];
	} else if (part < 1.5) {
		float ring = length(cell.xz);
		color = mix(vec3(0.045, 0.075, 0.11), vec3(0.10, 0.16, 0.22), step(0.62, hash(cell.xz * 40.0 + floor(TIME * 3.0)) * ring * 3.0));
	} else {
		float edge = 1.0 - abs(dot(face, VIEW));
		float bands = noise(vec2(atan(cell.x, cell.z) * 3.0, cell.y * 14.0 - stepped(TIME, 10.0) * 3.0) + seed);
		float tone = 3.6 - turned * 1.6 - bands * 1.6 - step(0.62, edge) * 1.6;
		color = water_tones[int(clamp(floor(tone), 0.0, 5.0))];
		if (!shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, 0.55 + 0.6 * edge + 0.3 * bands)) {
			discard;
		}
		shines = 0.25;
	}
	ALBEDO = for_screen(color) * 0.66;
	EMISSION = for_screen(color) * shines;
	NORMAL = face;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.5, 1.0, smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION) / PI;
}
