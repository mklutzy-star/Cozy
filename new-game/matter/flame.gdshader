shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://flecks/fx.gdshaderinc"
// A flame in four flat colours that licks upward. Its picture is only 20 by 28
// pixels. A wisp has eyes.

uniform float seed = 0.0;
// Bends the tip sideways, as a wind or its own speed would.
uniform float lean = 0.0;
uniform bool eyes = false;
// Where the eyes look, and how far they are open.
uniform vec2 gaze = vec2(0.0);
uniform float open = 1.0;
uniform vec3 core = vec3(1.0, 0.95, 0.70);
uniform vec3 inner = vec3(1.0, 0.80, 0.33);
uniform vec3 outer = vec3(0.98, 0.51, 0.16);
uniform vec3 rim = vec3(0.74, 0.21, 0.09);

void vertex() {
	MODELVIEW_MATRIX = upright(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX);
}

void fragment() {
	// UV.y runs down, and the flame grows up.
	vec2 at = chunky(vec2(UV.x, 1.0 - UV.y), vec2(20.0, 28.0));
	float time = stepped(TIME, 15.0) + seed;
	float sway = (noise(vec2(at.y * 2.2 - time * 2.4, seed)) - 0.5) * at.y * 0.95 + lean * at.y * at.y;
	float side = (at.x - 0.5) * 2.0 - sway;
	float wide = 0.78 * smoothstep(-0.12, 0.2, at.y) * pow(max(1.0 - at.y, 0.0), 0.62);
	float lick = noise(vec2(side * 2.3 + seed * 3.0, at.y * 3.2 - time * 3.1)) * 0.62 + noise(vec2(side * 5.5, at.y * 7.0 - time * 5.2 + seed)) * 0.38;
	float heat = (1.0 - abs(side) / max(wide, 0.001)) * (1.12 - at.y * 0.62) + (lick - 0.52) * (0.35 + at.y * 1.7);
	vec3 color;
	if (heat > 0.72) {
		color = core;
	} else if (heat > 0.46) {
		color = inner;
	} else if (heat > 0.2) {
		color = outer;
	} else if (heat > 0.06) {
		color = rim;
	} else {
		discard;
	}
	if (eyes) {
		vec2 face = vec2((at.x - 0.5) - gaze.x * 0.09, at.y - 0.31 - gaze.y * 0.05);
		float eye_tall = 0.085 * open + 0.012;
		if (abs(abs(face.x) - 0.115) < 0.034 && abs(face.y) < eye_tall) {
			color = vec3(0.19, 0.08, 0.07);
			if (open > 0.6 && abs(abs(face.x) - 0.115) < 0.034 && face.y > eye_tall * 0.3 && face.x * sign(face.x) < 0.115) {
				color = vec3(1.0, 0.93, 0.78);
			}
		}
	}
	ALBEDO = for_screen(color);
}
