shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://magic/fx.gdshaderinc"
// A bow in six flat colours that are mixed only by every other pixel where two of them
// meet. Red is outside. Rainbow makes the line that it goes along, and here it becomes a band
// that is turned to whoever looks, wider in the middle than at its ends. Far off its pixels
// are bigger, so that they don't shimmer.

uniform vec3 tones[6];
uniform float wide = 1.0;
// It is there from so far along to so far along, in metres.
uniform float gone = 0.0;
uniform float drawn = 1000.0;
uniform float full_length = 10.0;

varying float broad;
varying float far_off;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 across = cross(TANGENT, at - CAMERA_POSITION_WORLD);
	across = length(across) > 0.001 ? normalize(across) : NORMAL;
	broad = wide * mix(0.3, 1.0, sin(clamp(UV.x / full_length, 0.0, 1.0) * PI));
	far_off = distance(at, CAMERA_POSITION_WORLD);
	VERTEX += across * (dot(across, NORMAL) < 0.0 ? -1.0 : 1.0) * (UV.y - 0.5) * broad;
}

void fragment() {
	float pixel = 0.05 * exp2(floor(max(log2(far_off / 9.0), 0.0)));
	float rows = max(floor(broad / pixel + 0.5), 6.0);
	vec2 at = floor(vec2(UV.x / pixel, UV.y * rows));
	bool every_other = mod(at.x + at.y, 2.0) < 0.5;
	// From near by its two rims are half gone.
	if (rows > 13.0 && (at.y < 1.0 || at.y > rows - 2.0) && every_other) {
		discard;
	}
	float ragged = (at.x + 0.5) * pixel + (hash(vec2(at.y, 4.0)) - 0.5) * 0.9;
	if (ragged > drawn || ragged < gone) {
		discard;
	}
	float share = (at.y + 0.5 + (every_other ? 0.6 : -0.6)) / rows;
	vec3 color = tones[5 - int(clamp(floor(share * 6.0), 0.0, 5.0))];
	// The end that is being drawn is white hot.
	float fresh = drawn - ragged;
	float hides = noise(vec2(UV.x * 0.35, UV.y * 2.0)) > 0.5 ? 0.72 : 0.58;
	if (fresh < 1.6) {
		color = fresh < 0.6 ? vec3(1.0) : mix(color, vec3(1.0), 0.5);
		hides = 0.92;
	}
	ALBEDO = for_screen(color);
	ALPHA = hides;
}
