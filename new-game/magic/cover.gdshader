shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// Snow, ash or dust on the ground, in small flat squares of three tones. It comes from the
// middle outwards with a ragged rim. Where a foot has pressed it down it lies lower, and the
// side of the print away from the sun is dark.

// How much lies in each square, from 0 to 1.
uniform sampler2D thick : filter_nearest, repeat_disable;
uniform float squares = 48.0;
uniform float seed = 0.0;
// How far it has come, from 0 to 1, and how much of it has gone everywhere since.
uniform float grown = 1.0;
uniform float worn = 0.0;
// Metres that it is thick where nobody has trodden on it.
uniform float high = 0.06;
uniform vec3 light = vec3(1.0);
uniform vec3 middle = vec3(0.9);
uniform vec3 dark = vec3(0.6);

// How much of it is left inside its rim at a place, below 0 outside.
float inside(vec2 uv) {
	float rough = noise(uv * 11.0 + seed);
	float rim = grown * 1.06 - length(uv - 0.5) * 2.0 - (1.0 - rough) * 0.32;
	return min(rim, 1.0 - worn * 1.15 - (1.0 - rough) * 0.15);
}

void vertex() {
	VERTEX.y += high * textureLod(thick, UV, 0.0).r * clamp(inside(UV) * 5.0, 0.0, 1.0);
}

void fragment() {
	vec2 at = chunky(UV, vec2(squares));
	float left = inside(at);
	if (left < 0.0 || !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, 0.35 + left * 7.0)) {
		discard;
	}
	float lies = texture(thick, at).r;
	// The square beside it on the side of the sun, and the one across.
	float sunward = texture(thick, at + vec2(1.0, 0.0) / squares).r;
	float across = texture(thick, at + vec2(-1.0, 0.0) / squares).r;
	float grain = hash(floor(UV * squares) + seed);
	vec3 color = grain > 0.72 ? light : middle;
	if (lies < 0.6) {
		color = sunward - lies > 0.3 ? mix(dark, vec3(0.0), 0.15) : dark;
	} else if (across < 0.6) {
		color = light;
	} else if (left < 0.05) {
		color = mix(middle, dark, 0.6);
	}
	ALBEDO = for_screen(color);
}
