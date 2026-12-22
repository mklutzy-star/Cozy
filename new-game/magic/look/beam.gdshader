shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/look/look.gdshaderinc"
// A beam of something that runs: streaks in the four tones of an element, along a tube one
// metre long that is stretched to its length. UV.x runs along it and UV.y round it.

uniform vec3 tones[4];
uniform float speed = 6.0;
// How many holes are torn in it, from 0 to 1.
uniform float torn = 0.0;
// 1 for lines of force that run along it in short bits.
uniform float lines = 0.0;
// How many streaks there are round it.
uniform float round_it = 7.0;
// 1 for one that is bent into a ring. That is one metre to UV.x.
uniform float is_ring = 0.0;

varying float along;

void vertex() {
	along = UV.x * length(MODEL_MATRIX[1].xyz);
	float wave = sin(along * 5.0 - TIME * speed * 2.2) * 0.07 + sin(along * 2.3 - TIME * speed * 1.4) * 0.05;
	if (is_ring > 0.0) {
		VERTEX += NORMAL * wave * 0.4;
	} else {
		VERTEX.xz *= 1.0 + wave * (1.0 - lines);
	}
}

void fragment() {
	float time = stepped(TIME, 18.0);
	float at = floor(along * 26.0) / 26.0;
	float side = floor(UV.y * round_it * 3.0) / 3.0;
	float facing = dot(normalize(NORMAL), normalize(VIEW));
	vec3 color;
	if (lines > 0.0) {
		float which = floor(UV.y * round_it);
		float bit = along * 6.0 - time * (1.5 + hash(vec2(which, 2.0))) + hash(vec2(which, 1.0)) * 9.0;
		bool strand = abs(fract(UV.y * round_it) - 0.5) < 0.24 && fract(bit) > 0.16 && hash(vec2(which, floor(bit))) > 0.25;
		if (!strand && !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, facing < 0.4 ? 0.7 : 0.05)) {
			discard;
		}
		color = facing < 0.25 ? tones[0] : (hash(vec2(which, 7.0)) > 0.45 ? tones[1] : tones[3]);
	} else {
		float run = at * 1.4 - time * speed;
		float streak = coil(vec2(side, run), round_it, 0.0) * 0.6 + coil(vec2(side * 2.0, run * 2.1), round_it * 2.0, 0.0) * 0.4;
		if (torn > 0.0 && streak < torn * 0.62) {
			discard;
		}
		float deep = facing * 0.75 + (0.5 - streak) * 0.9;
		color = deep < 0.24 ? tones[0] : (deep < 0.5 ? tones[1] : (deep < 0.78 ? tones[2] : tones[3]));
	}
	ALBEDO = for_screen(color);
}
