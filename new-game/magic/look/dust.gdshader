shader_type spatial;
render_mode unshaded, blend_mix, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://magic/fx.gdshaderinc"
// Fine dust on whatever faces up inside a low box. The depth picture says what is seen
// through the box and where that is, so the dust lies on steps, tables and stones alike. Only
// the back of the box is drawn, so that it is still there when the camera is in it.

uniform sampler2D depths : hint_depth_texture, repeat_disable, filter_nearest;
// How much of it has come down, from 0 to 1.
uniform float settled = 1.0;
// Grains in a metre.
uniform float fine = 34.0;

varying flat vec3 middle;
varying flat vec3 half_size;

void vertex() {
	middle = MODEL_MATRIX[3].xyz;
	half_size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz) * 0.5, length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	float depth = texture(depths, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 there = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 seen = (INV_VIEW_MATRIX * vec4(there.xyz / there.w, 1.0)).xyz;
	vec3 off = (seen - middle) / half_size;
	float out_to = length(off.xz);
	// Which way it faces there: towards whoever sees it.
	vec3 up = normalize(cross(dFdx(seen), dFdy(seen)));
	up *= dot(up, CAMERA_POSITION_WORLD - seen) < 0.0 ? -1.0 : 1.0;
	if (out_to > 1.0 || abs(off.y) > 1.0 || up.y < 0.55) {
		discard;
	}
	vec2 grain = floor(seen.xz * fine);
	float lumps = noise(seen.xz * 2.1) * 0.55 + noise(grain / fine * 8.0) * 0.45;
	float thick = settled * (1.25 - 0.75 * out_to * out_to) - lumps * 0.75 - hash(grain) * 0.42;
	if (thick <= 0.0) {
		discard;
	}
	ALBEDO = for_screen(thick > 0.32 ? vec3(0.86, 0.78, 0.61) : vec3(0.70, 0.61, 0.45));
	ALPHA = thick > 0.32 ? 0.62 : 0.42;
}
