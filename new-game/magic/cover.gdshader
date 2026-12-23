shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// Snow, ash or dust on the ground, in small flat squares of three tones. It comes from the
// middle outwards with a ragged rim. Where a foot has pressed it down it lies lower, and the
// side of the print away from the sun is dark. Prints with lightning in them shine blue, and
// so does the snow round them.

// How much lies in each square, from 0 to 1, and whether it glows.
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
uniform float glows = 0.0;

const vec3 LIT[5] = vec3[5](vec3(0.77, 0.957, 1.0), vec3(0.56, 0.89, 1.0), vec3(0.275, 0.725, 1.0), vec3(0.184, 0.545, 1.0), vec3(0.13, 0.30, 0.90));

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
	if (glows > 0.0) {
		float shines = 0.0;
		for (int n = 0; n < 8; n++) {
			vec2 off = vec2(cos(float(n) * 0.7854), sin(float(n) * 0.7854));
			shines = max(shines, step(0.4, texture(thick, at + round(off) / squares).g) * 0.7);
			shines = max(shines, step(0.4, texture(thick, at + round(off * 2.0) / squares).g) * 0.45);
			shines = max(shines, step(0.4, texture(thick, at + round(off * 3.0) / squares).g) * 0.2);
		}
		float its = texture(thick, at).g;
		// It beats, slowly: a light goes along each foot from the heel to the toe.
		float beat = fract(stepped(TIME, 8.0) * 0.45 - (at.x + at.y) * 2.0);
		if (its > 0.4) {
			bool is_edge = sunward - lies > 0.3 || texture(thick, at + vec2(0.0, 1.0) / squares).r - lies > 0.3;
			int tone = is_edge ? 4 : (its > 0.8 ? 0 : 2) + (beat < 0.25 ? 0 : 1);
			color = mix(dark, LIT[tone], glows);
		} else if (shines > 0.0) {
			color = mix(color, LIT[shines > 0.6 ? 1 : 0], shines * glows);
		}
	}
	ALBEDO = for_screen(color);
}
