shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/look/look.gdshaderinc"
// Where a ball breaks: a jagged star that opens, goes hollow and wears away, or with
// `flat_on` a ring that runs out over what it hit. The mesh is a square.

uniform vec3 tones[4];
uniform float flat_on = 0.0;
instance uniform float age = 0.3;
instance uniform float own = 0.0;

varying flat float pixels;

void vertex() {
	pixels = clamp(floor(length(MODEL_MATRIX[0].xyz) * 34.0), 20.0, 120.0);
	if (flat_on < 0.5) {
		MODELVIEW_MATRIX = towards(VIEW_MATRIX, MODEL_MATRIX);
	}
}

void fragment() {
	vec2 at = chunky(UV, vec2(pixels)) * 2.0 - 1.0;
	float far = length(at);
	float points = flat_on > 0.5 ? 23.0 : 11.0;
	float place = (atan(at.y, at.x) / TAU + 0.5) * points + own;
	float cell = floor(place);
	float mine = hash(vec2(mod(cell, points), own + 2.0));
	float off = abs(fract(place) - 0.5) * 2.0;
	float opened = 1.0 - pow(1.0 - min(age * 1.6, 1.0), 3.0);
	float tip = opened * (flat_on > 0.5 ? 0.86 + 0.14 * mine : 0.5 + 0.5 * mine);
	float edge = tip * (1.0 - (flat_on > 0.5 ? 0.16 : 0.52) * off);
	float hollow = clamp(age * 1.5 - 0.35, 0.0, 1.0) * edge * 1.02 + (flat_on > 0.5 ? opened * 0.55 : 0.0);
	float into = (far - hollow) / max(edge - hollow, 0.001);
	if (far > edge || far < hollow || !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, 1.5 - age * 1.4)) {
		discard;
	}
	float tone = into * 2.2 + age * 1.6 + (noise(at * 7.0 + own) - 0.5) * 0.9;
	ALBEDO = for_screen(tone < 0.8 ? tones[0] : (tone < 1.6 ? tones[1] : (tone < 2.5 ? tones[2] : tones[3])));
}
