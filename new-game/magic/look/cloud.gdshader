shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/look/look.gdshaderinc"
// A small cloud on a card. It can let go of rain or snow, or be a puff of steam that
// rises and wears away. INSTANCE_CUSTOM.y says when each puff starts.

uniform vec3 top = vec3(1.0);
uniform vec3 middle = vec3(0.90, 0.94, 0.97);
uniform vec3 low = vec3(0.76, 0.83, 0.90);
uniform float pixels = 26.0;
uniform float rain = 0.0;
uniform float snow = 0.0;
uniform float steam = 0.0;

varying flat float own;
varying flat float gone;

const vec3 PUFFS[6] = vec3[6](vec3(0.0, 0.22, 0.46), vec3(-0.46, 0.12, 0.32), vec3(0.46, 0.12, 0.34), vec3(-0.2, 0.36, 0.34), vec3(0.24, 0.4, 0.32), vec3(0.78, 0.06, 0.2));

void vertex() {
	own = INSTANCE_CUSTOM.x;
	gone = 0.0;
	float wide = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = towards(VIEW_MATRIX, MODEL_MATRIX);
	if (steam > 0.0) {
		float age = fract(stepped(TIME, 15.0) * 0.42 + INSTANCE_CUSTOM.y);
		gone = age;
		MODELVIEW_MATRIX[3].xyz += VIEW_MATRIX[1].xyz * wide * age * 1.3;
		VERTEX *= 0.45 + 0.75 * age;
	}
}

void fragment() {
	vec2 at = chunky(UV, vec2(pixels)) * 2.0 - 1.0;
	at.y = -at.y;
	float inside = 9.0;
	for (int n = 0; n < 6; n++) {
		inside = min(inside, length((at - PUFFS[n].xy) * vec2(1.0, 1.15)) / PUFFS[n].z);
	}
	bool cloud = inside < 1.0 && at.y > -0.12;
	vec3 color = inside < 0.62 && at.y > 0.2 || at.y > 0.46 ? top : (at.y > 0.06 ? middle : low);
	if (!cloud) {
		if (rain + snow <= 0.0 || at.y > 0.0 || abs(at.x) > 0.62) {
			discard;
		}
		float column = floor((at.x + 1.0) * pixels * 0.5);
		float fall = fract(hash(vec2(column, own * 9.0)) + stepped(TIME, 15.0) * (rain > 0.0 ? 1.9 : 0.5) + at.y * 0.9);
		bool drop = hash(vec2(column, 4.0 + own)) > 0.55 && fall < (rain > 0.0 ? 0.26 : 0.09);
		if (!drop) {
			discard;
		}
		color = rain > 0.0 ? vec3(0.75, 0.91, 1.0) : vec3(1.0);
	}
	if (gone > 0.0 && !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, 1.1 - gone * 1.15)) {
		discard;
	}
	ALBEDO = for_screen(color);
}
