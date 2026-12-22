shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/look/look.gdshaderinc"
// Strength: bright notched rings that turn close round a ball, one for each time it is
// stronger. The card is three radii across.

uniform float rings = 1.0;
uniform vec3 tone = vec3(1.0, 0.95, 0.76);

varying flat float pixels;

void vertex() {
	float wide = length(MODEL_MATRIX[0].xyz);
	pixels = grid(wide / 3.0) * 1.2;
	MODELVIEW_MATRIX = towards(VIEW_MATRIX, MODEL_MATRIX);
}

void fragment() {
	vec2 at = (floor((UV - 0.5) * 3.0 * pixels) + 0.5) / pixels;
	float far = length(at);
	float time = stepped(TIME, 15.0);
	float which = floor((far - 1.06) / 0.13);
	float in_ring = fract((far - 1.06) / 0.13);
	float turn = atan(at.y, at.x) / TAU + time * (mod(which, 2.0) < 0.5 ? 0.16 : -0.22);
	float beat = 0.55 + 0.1 * sin(time * 6.0 + which);
	if (which < 0.0 || which >= rings || in_ring > beat || fract(turn * 12.0) > 0.7) {
		discard;
	}
	ALBEDO = for_screen(in_ring < 0.3 ? vec3(1.0) : tone);
}
