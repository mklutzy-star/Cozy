shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// A pair of eyes for a thing that has woken up, 26 by 14 pixels.

uniform float open = 1.0;
uniform vec2 gaze = vec2(0.0);
// 0 is calm, 1 is happy and 2 is frightened.
uniform int mood = 0;

void fragment() {
	vec2 at = floor(UV * vec2(26.0, 14.0)) + 0.5 - vec2(13.0, 7.0) - vec2(gaze.x * 2.2, -gaze.y * 1.6);
	vec2 off = vec2(abs(at.x) - 6.0, at.y);
	float shape = length(off / vec2(2.5, 0.7 + 3.4 * open));
	if (mood == 1 && open > 0.5) {
		// Shut in a smile.
		shape = off.y > 1.0 ? 9.0 : abs(length(off * vec2(1.0, 0.9)) - 2.7) / 1.0;
	} else if (mood == 2) {
		shape = length(off) / (3.6 * max(open, 0.3));
	}
	vec3 color;
	if (shape < 1.0) {
		color = vec3(1.0);
		if (mood == 2 && length(off - vec2(0.0, 0.5)) < 1.3) {
			color = vec3(0.16, 0.20, 0.36);
		}
	} else if (shape < 1.42) {
		color = vec3(0.55, 0.74, 1.0);
	} else if (shape < 1.85 && mood != 1) {
		color = vec3(0.15, 0.20, 0.38);
	} else {
		discard;
	}
	ALBEDO = for_screen(color);
}
