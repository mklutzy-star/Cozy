shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/look/look.gdshaderinc"
// What burns and shines round a ball. It is one card behind it, that always faces you:
// flames that rise off its edge, black ones off its night side, and rays and a halo.
// Everything here is measured in radii of the ball, and the card is WIDE of them across.

const float WIDE = 4.0;

// Where the edge of the ball is.
uniform float edge = 0.68;
// How tall the flames are at the top, and their colours from the foot to the tip.
uniform float flames = 0.0;
uniform vec3 tones[3];
uniform float shadows = 0.0;
uniform vec3 shades[3];
// 1 keeps the black flames on the night side.
uniform float one_side = 0.0;
uniform float rays = 0.0;
uniform float sun = 0.0;
uniform vec3 halo = vec3(1.0, 0.62, 0.30);
uniform float glow = 0.0;
// Nothing is drawn this near to the middle, for a ball that can be looked through.
uniform float hole = 0.0;

varying flat float own;
varying flat float pixels;

void vertex() {
	own = floor(INSTANCE_CUSTOM.x * 53.0);
	float wide = length(MODEL_MATRIX[0].xyz);
	pixels = grid(wide / WIDE);
	MODELVIEW_MATRIX = towards(VIEW_MATRIX, MODEL_MATRIX);
	MODELVIEW_MATRIX[3].xyz *= 1.0 + 0.5 * wide / WIDE / max(length(MODELVIEW_MATRIX[3].xyz), 0.01);
}

// How deep in a tongue of flame this is: above 0 inside, and about 1 at its foot.
float tongue(vec2 at, float tall, float many, float time, float seed) {
	float far = length(at);
	float out_from = max(far - edge, 0.0);
	// They leave the ball straight and then bend upwards.
	vec2 bent = at - vec2(0.0, 0.62 * out_from);
	float round_it = atan(bent.x, bent.y) / TAU;
	float up = 0.5 + 0.5 * cos(round_it * TAU);
	float lick = (noise(vec2(round_it * 14.0 + seed * 3.0, far * 4.0 - time * 3.2)) - 0.5) * 1.5 * min(out_from * 2.5, 1.0);
	float place = round_it * many + lick;
	float cell = floor(place + 0.5);
	float mine = hash(vec2(mod(cell, many), seed));
	float beat = 0.8 + 0.2 * sin(time * (4.0 + 5.0 * mine) + mine * 40.0);
	float long_one = tall * mix(0.3, 1.0, up * up) * (0.62 + 0.38 * mine) * beat;
	float high = (far - edge * 0.86) / max(long_one + edge * 0.14, 0.01);
	return high > 1.0 ? -1.0 : pow(1.0 - max(high, 0.0), 0.62) * 1.32 - abs(place - cell) * 2.0;
}

void fragment() {
	vec2 at = (floor((UV - 0.5) * WIDE * pixels) + 0.5) / pixels;
	at.y = -at.y;
	float far = length(at);
	float time = stepped(TIME, 12.0);
	vec4 seen = vec4(0.0);
	if (glow > 0.0) {
		float steps = far < edge * 1.14 ? 0.32 : (far < edge * 1.28 ? 0.2 : (far < edge * 1.44 ? 0.1 : 0.0));
		seen = vec4(halo, steps * glow);
	}
	if (rays > 0.0) {
		float round_it = atan(at.y, at.x) / TAU * 16.0 + time * 0.12 + own;
		float spoke = floor(round_it + 0.5);
		float off = abs(round_it - spoke) * TAU / 16.0 * far;
		float reach = edge * (mod(spoke, 2.0) < 0.5 ? 2.15 : 1.66) * (0.95 + 0.07 * sin(time * 2.4 + spoke * 2.3));
		if (far < reach && off < 0.1 * edge * (reach - far) / (reach - edge * 0.7) + 0.35 / pixels) {
			seen = vec4(mix(vec3(1.0, 0.93, 0.66), vec3(1.0), step(far, edge * 1.25) * 0.6), 0.95 * rays);
		}
	}
	if (shadows > 0.0) {
		float side = one_side > 0.0 ? smoothstep(-0.05, 0.5, dot(at / max(far, 0.001), normalize(vec2(0.80, -0.36)))) : 1.0;
		float deep = max(tongue(at, shadows * side, 11.0, time * 0.7, 3.0 + own), tongue(at, shadows * side * 0.74, 17.0, time * 0.8, 8.0 + own));
		if (deep > 0.0 && side > 0.05) {
			seen = vec4(deep > 0.55 ? shades[0] : (deep > 0.24 ? shades[1] : shades[2]), 1.0);
		}
	}
	if (flames > 0.0) {
		float deep = max(tongue(at, flames, 9.0, time, 1.0 + own), tongue(at, flames * 0.7, 14.0, time * 1.2, 5.0 + own));
		if (deep > 0.0) {
			seen = vec4(deep > 0.72 ? tones[0] : (deep > 0.34 ? tones[1] : tones[2]), 1.0);
		}
	}
	if (sun > 0.0) {
		float to_sun = length(at - vec2(-0.98, 0.84));
		if (to_sun < 0.30) {
			seen = to_sun < 0.13 ? vec4(1.0) : (to_sun < 0.19 ? vec4(1.0, 0.90, 0.55, 1.0) : vec4(1.0, 0.90, 0.55, max(0.4, seen.a)));
		}
	}
	if (far < hole || seen.a <= 0.0 || !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, seen.a)) {
		discard;
	}
	ALBEDO = for_screen(seen.rgb);
}
