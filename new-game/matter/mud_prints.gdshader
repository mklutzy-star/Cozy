shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled, blend_mix;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/look/sole.gdshaderinc"
// Footprints pressed into mud. The wall on the far side of each catches the sun, and the
// one on the near side is dark. INSTANCE_CUSTOM.x is 1 for a left foot, and .y how much of
// it the mud has not filled in again.

const vec2 SUN = vec2(0.84, 0.54);

uniform vec3 sole_tone = vec3(0.13, 0.09, 0.055);
uniform vec3 nail_tone = vec3(0.25, 0.18, 0.11);
uniform vec3 lit_tone = vec3(0.60, 0.48, 0.33);
uniform vec3 dark_tone = vec3(0.08, 0.055, 0.035);

varying flat float left;
varying flat float deep;
varying flat vec2 towards;

void vertex() {
	left = INSTANCE_CUSTOM.x;
	deep = INSTANCE_CUSTOM.y;
	towards = normalize(vec2(dot(vec3(SUN.x, 0.0, SUN.y), MODEL_MATRIX[0].xyz), dot(vec3(SUN.x, 0.0, SUN.y), MODEL_MATRIX[2].xyz)) + vec2(0.0001));
	// The mud is lumpy, so it is drawn a little nearer than it is.
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(seen * (1.0 - 0.07 / max(length(seen), 0.2)), 1.0);
}

void fragment() {
	vec2 off;
	float shape = sole(UV, left, off);
	if (shape > 1.0) {
		discard;
	}
	vec3 color = nails(UV) > 0.5 ? nail_tone : sole_tone;
	if (shape > 0.66) {
		color = dot(normalize(off), towards) < -0.15 ? lit_tone : dark_tone;
	}
	ALBEDO = for_screen(color);
	ALPHA = 0.9 * deep;
}
