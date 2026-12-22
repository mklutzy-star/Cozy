#include "res://magic/fx.gdshaderinc"
// Real darkness, a ball of it. It darkens whatever is seen through it, and more so the
// longer the way through it is, so that it is black from outside and from inside. It asks
// the depth picture where that way ends. From outside, black flames stand all round it.
// darkness.gdshader is for that, and darkness_within.gdshader for when the camera is in it.

const vec3 SHADES[4] = vec3[4](vec3(0.012, 0.008, 0.035), vec3(0.055, 0.03, 0.13), vec3(0.17, 0.09, 0.36), vec3(0.50, 0.34, 0.90));

uniform sampler2D depths : hint_depth_texture, repeat_disable, filter_nearest;
// How big it is now, in metres, and how black it gets.
uniform float reach = 4.0;
uniform float deep = 1.0;
// 1 for whoever cast it, while they are in it. They see what is in there with them.
uniform float sees = 0.0;
// How much of the light it takes at most. Less than 1 is only dusk.
uniform float most = 1.0;
// How high the flames round it are, in metres, and how many.
uniform float flames = 0.9;
uniform float many = 13.0;
// Big pixels in a metre.
uniform float fine = 15.0;

varying flat vec3 middle;

// How far a flame stands out here, from 0 to 1. `round_it` goes once round from 0 to 1.
float tongue(float round_it, float count, float time, float seed) {
	float lick = (noise(vec2(round_it * 11.0 + seed, time * 1.3)) - 0.5) * 0.9;
	float place = round_it * count + lick;
	float cell = floor(place + 0.5);
	float mine = hash(vec2(mod(cell, count), seed));
	float beat = 0.78 + 0.22 * sin(time * (2.0 + 3.0 * mine) + mine * 40.0);
	return (0.45 + 0.55 * mine) * beat * pow(max(1.0 - abs(place - cell) * 2.0, 0.0), 1.4);
}

void vertex() {
	middle = MODELVIEW_MATRIX[3].xyz;
}

void fragment() {
	float depth = texture(depths, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 there = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float far = length(there.xyz / there.w);
	vec3 way = -VIEW;
	float time = stepped(TIME, 10.0);
	// Where the way comes nearest to its middle, and where that is on a picture of it that
	// faces the camera.
	float half_way = dot(way, middle);
	vec3 gap = way * half_way - middle;
	vec3 ahead = normalize(middle);
	vec3 side = normalize(cross(ahead, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
	vec2 near = vec2(dot(gap, side), dot(gap, cross(side, ahead)));
	near *= length(gap) / max(length(near), 0.0001);
	near = (floor(near * fine) + 0.5) / fine;
	float off = length(near);
	// Whoever is in it with their eyes behind them doesn't see the flames.
	bool outside = length(middle) > reach && sees < 0.5;
	float core = reach - (outside ? flames * 0.5 : 0.0);
	float edge = core;
	if (outside) {
		vec2 bent = near - vec2(0.0, 0.7 * max(off - core, 0.0));
		float round_it = atan(bent.x, bent.y) / TAU + 0.5;
		float up = 0.5 - 0.5 * cos(round_it * TAU);
		float stands = max(tongue(round_it, many, time, 3.0), 0.75 * tongue(round_it, floor(many * 1.6), time, 8.0));
		edge += flames * stands * mix(0.3, 1.0, up);
	}
	if (off >= edge) {
		discard;
	}
	float across = sqrt(edge * edge - off * off);
	float from = max(half_way - across, 0.0);
	float to = min(half_way + across, far);
	if (to <= from) {
		discard;
	}
	float black = 1.0 - exp(-(to - from) * 1.25 * deep);
	vec3 color = SHADES[0];
	if (outside) {
		// The flames are lighter towards their tips, and smoke rises over the rest.
		float tip = (off - core + flames * 0.12) / max(edge - core + flames * 0.12, 0.01);
		if (tip > 0.0) {
			color = tip > 0.8 ? SHADES[3] : (tip > 0.45 ? SHADES[2] : SHADES[1]);
			black = max(black, 0.92);
		} else {
			float smoke = noise(vec2(near.x * 1.6, near.y * 0.7 - time * 0.7)) * 0.65 + noise(vec2(near.x * 4.1 + 7.0, near.y * 1.6 - time * 1.5)) * 0.35;
			smoke *= 0.7 + 0.5 * off / core;
			color = shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, smoothstep(0.5, 0.8, smoke)) ? SHADES[1] : SHADES[0];
		}
	}
	// Out of it nobody sees anything.
	float beyond = smoothstep(0.0, 2.5, far - half_way - across);
	black *= mix(1.0, mix(0.58, 1.0, beyond), sees);
	// In steps, with a pattern between one step and the next.
	float share = min(black, most) * 7.0;
	black = (floor(share) + (shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, fract(share)) ? 1.0 : 0.0)) / 7.0;
	ALBEDO = for_screen(color);
	ALPHA = min(black, 0.985);
}
