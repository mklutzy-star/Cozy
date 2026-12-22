shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/ward.gdshaderinc"
// What fills a Threshold between its lines: folds of light, like a curtain with
// no thickness, brightest round the frame.

uniform vec2 size = vec2(2.0);
uniform vec4 color : source_color = vec4(1.0);
uniform vec4 pale : source_color = vec4(1.0);
uniform vec4 deep : source_color = vec4(0.5, 0.67, 1.0, 1.0);
// How much of it is up, from the middle outwards.
uniform float grown = 0.0;
// A wind on it.
uniform float shiver = 0.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
	// Just behind its lines, whichever side it is seen from.
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	VERTEX.z -= sign(eye.z) * 0.012;
}

void fragment() {
	vec2 spot = (floor(at.xy * 32.0) + 0.5) / 32.0;
	float time = stepped(TIME, 12.0);
	float from_middle = length((spot - vec2(0.0, size.y * 0.5)) / size) + (noise(spot * 7.0) - 0.5) * 0.16;
	if (from_middle > grown * 0.9) {
		discard;
	}
	float edge = min(size.x * 0.5 - abs(spot.x), min(spot.y, size.y - spot.y));
	float sway = sin(spot.y * 2.2 + time * 0.8) * 0.3 + shiver * sin(spot.y * 9.0 + time * 17.0) * 0.3;
	float folds = noise(vec2((spot.x + sway) * 3.2, spot.y * 0.55 - time * 0.4));
	float glint = fract((spot.x * 0.7 + spot.y) * 0.24 - time * 0.13);
	float ring = rings(vec3(spot, 0.0), 2.6, 1.2);
	float light = 0.06 + 0.34 * (1.0 - smoothstep(0.0, 0.4, edge)) + (folds > 0.6 ? 0.24 : (folds < 0.34 ? 0.16 : 0.0)) + (glint > 0.94 ? 0.32 : 0.0);
	light += shiver * 0.2 + (from_middle > grown * 0.9 - 0.08 && grown < 1.0 ? 0.6 : 0.0);
	if (!shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, max(light, ring))) {
		discard;
	}
	ALBEDO = for_screen(ring > 0.45 ? vec3(1.0) : (folds > 0.6 || glint > 0.94 || ring > 0.1 ? pale.rgb : (folds < 0.34 ? deep.rgb : color.rgb)));
}
