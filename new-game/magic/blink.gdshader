shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://magic/fx.gdshaderinc"
// All of a spell's strength in one blink: a hard white star, then a ring that
// shoots outwards, then the dark that is left on the eye.

uniform vec4 color : source_color = vec4(1.0);
uniform vec4 pale : source_color = vec4(1.0);
// Frames since it went off, 24 to the second.
uniform float frame = 0.0;

void vertex() {
	float wide = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * wide, INV_VIEW_MATRIX[1] * wide, INV_VIEW_MATRIX[2] * wide, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 at = chunky(UV, vec2(56.0)) - 0.5;
	float out_by = length(at) * 2.0;
	float turn = atan(at.y, at.x);
	float now = floor(frame);
	vec3 tone = vec3(1.0);
	if (now < 3.0) {
		// Four long points and four short ones.
		float four = pow(abs(cos(turn * 2.0)), 14.0);
		float eight = pow(abs(cos(turn * 4.0)), 8.0);
		float edge = 0.2 + (now < 1.0 ? 0.78 : 0.6) * four + 0.2 * eight * (1.0 - four);
		if (out_by > edge) {
			discard;
		}
		tone = out_by > edge * 0.72 ? pale.rgb : vec3(1.0);
	} else if (now < 9.0) {
		float along = (now - 3.0) / 5.0;
		float ring = mix(0.4, 0.98, sqrt(along));
		float thick = mix(0.2, 0.045, along);
		if (out_by > ring || out_by < ring - thick) {
			discard;
		}
		tone = now < 5.0 ? vec3(1.0) : (now < 7.0 ? pale.rgb : color.rgb);
	} else {
		float left = 1.0 - (now - 9.0) / 7.0;
		if (out_by > 0.5 * left + 0.1 || !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, 0.55 * left)) {
			discard;
		}
		tone = vec3(0.03, 0.035, 0.08);
	}
	ALBEDO = for_screen(tone);
}
