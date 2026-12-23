shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/look/look.gdshaderinc"
// What has no body, standing as a wall: water that falls, rays of light, hanging shadow,
// wind that rises and rain. It is drawn on the sides of a block and laid out in the wall,
// so that it goes on from one piece to the next. Each moves the way that it does in the
// world: water down, wind up, light not at all, and shadow as slowly as smoke.

// 0 for water, 1 for light, 2 for shadow, 3 for wind, 4 for rain and 5 for fire.
uniform int made_of = 0;
// From the brightest to the darkest.
uniform vec3 tones[4];
// How much of it is left out, from 0 to 1.
uniform float thin = 0.0;
// How far water swells, in radii.
uniform float swell = 0.0;
// How fast shadow sinks. Less than 0 rises, as steam does.
uniform float sinks = 0.3;
// Where the piece is in its wall and how much room it has there, both in radii.
instance uniform vec3 place = vec3(0.0);
instance uniform vec3 room = vec3(1.9, 1.9, 1.7);
// 1 for a piece at the left end of its wall, at its right end, on the ground and at the
// top. Nothing in here ends in a straight line: water wells up and runs over its ends in
// waves, and the others are torn along their edges.
instance uniform vec4 edge = vec4(0.0);

// How much more water moves along its top and its ends than on its sides.
const float WELLS = 7.0;
const vec3 SIDES[6] = vec3[6](vec3(0.0, 0.0, 1.0), vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, -1.0), vec3(-1.0, 0.0, 0.0), vec3(0.0, 1.0, 0.0), vec3(0.0, -1.0, 0.0));

varying vec3 spot;
varying flat vec3 facet;
varying flat float pixels;

void vertex() {
	facet = SIDES[int(UV2.x + 0.5)];
	pixels = grid(length(MODEL_MATRIX[1].xyz) / room.y);
	if (swell > 0.0) {
		vec3 at = VERTEX * room + place;
		// Which of its sides the corner is on. It moves straight out of those, and by where
		// it is in the wall, so that two pieces that meet in it move it alike.
		vec3 side = step(0.49, abs(VERTEX)) * sign(VERTEX);
		float wave = sin(at.y * 2.6 + TIME * 5.0 + at.x * 1.7) * 0.6 + sin(at.y * 5.1 + TIME * 7.3 - at.x * 2.9) * 0.4;
		vec3 out_by = vec3(0.0, 0.0, side.z * wave);
		// It wells up along the top, and its ends run down in waves.
		float crest = sin(at.x * 1.9 + TIME * 2.3) * 0.5 + sin(at.x * 4.3 - TIME * 3.7 + at.z) * 0.3 + noise3(vec3(at.x * 2.3, TIME * 1.3, at.z)) * 0.6 - 0.3;
		float down = sin(at.y * 2.9 + TIME * 5.5) * 0.45 + noise3(vec3(at.z * 1.7, at.y * 1.6 + TIME * 4.0, 3.0)) * 0.9 - 0.45;
		out_by.y = side.y > 0.0 ? edge.w * crest * WELLS : 0.0;
		out_by.x = side.x * (side.x < 0.0 ? edge.x : edge.y) * down * WELLS;
		if (side.y < 0.0 && edge.z > 0.0) {
			// And it spreads where it comes down on the ground.
			float splash = noise3(vec3(at.x * 2.1, TIME * 2.6, at.z * 2.1)) * 0.9 + 0.15;
			out_by.z += side.z * splash * WELLS * 0.8;
			out_by.x += side.x * (side.x < 0.0 ? edge.x : edge.y) * splash * WELLS * 0.5;
		}
		VERTEX += out_by * swell / room;
	}
	spot = VERTEX * room + place;
}

void fragment() {
	bool lid = abs(facet.y) > 0.5;
	// Along the wall and up it. On its ends, through it and up.
	vec2 on = lid ? spot.xz : (abs(facet.x) > 0.5 ? spot.zy + 31.0 : spot.xy);
	on = (floor(on * pixels) + 0.5) / pixels;
	// From 0 at the foot of the piece to 1 at its top.
	float high = clamp((spot.y - place.y) / room.y + 0.5, 0.0, 1.0);
	float time = stepped(TIME, 14.0);
	float foot = edge.z;
	float top = edge.w;
	// How far it is to the end of the wall, in radii. Far, for a piece in the middle.
	float along = clamp((spot.x - place.x) / room.x + 0.5, 0.0, 1.0);
	float to_end = min(edge.x > 0.0 ? along : 9.0, edge.y > 0.0 ? 1.0 - along : 9.0) * room.x;
	vec3 color = tones[1];
	float seen = 1.0;
	if (made_of == 0) {
		float column = floor(on.x * 2.6);
		float run = on.y * 0.8 + time * 2.6 + hash(vec2(column, 1.0)) * 5.0;
		float streak = noise(vec2(on.x * 7.5, run)) * 0.6 + noise(vec2(on.x * 17.0, run * 1.9)) * 0.4;
		if (lid) {
			streak = 0.45 + 0.4 * noise(on * 3.0 + time * 1.5);
		}
		color = streak > 0.7 ? tones[0] : (streak > 0.52 ? tones[1] : (streak > 0.3 ? tones[2] : tones[3]));
		// Foam where it comes down, and a crest where it wells up.
		if (!lid && foot > 0.0 && high < 0.1 + 0.2 * noise(vec2(on.x * 4.0, time * 3.0))) {
			color = tones[0];
		} else if (!lid && top > 0.0 && high > 0.93 - 0.06 * noise(vec2(on.x * 5.0, time * 2.0))) {
			color = tones[0];
		}
		seen = color == tones[0] ? 1.0 : 1.0 - thin;
	} else if (made_of == 1) {
		if (lid) {
			discard;
		}
		float column = floor(on.x * 5.0);
		float beat = 0.5 + 0.5 * sin(time * (1.0 + 2.0 * hash(vec2(column, 3.0))) + hash(vec2(column, 5.0)) * 40.0);
		float strong = hash(vec2(column, 7.0)) * 0.62 + beat * 0.38;
		// It thins out towards the top of the wall.
		float reach = top > 0.0 ? 1.0 - smoothstep(0.35 + 0.5 * hash(vec2(column, 11.0)), 1.0, high) : 1.0;
		// And its last rays are short and faint, each as it happens.
		reach *= clamp(to_end * 1.3 + hash(vec2(column, 17.0)) * 1.2 - 0.35 - high * 0.5, 0.0, 1.0);
		// No two rays begin at the same height.
		reach *= foot > 0.0 ? clamp((high - 0.3 * hash(vec2(column, 23.0))) * 5.0, 0.0, 1.0) : 1.0;
		color = strong > 0.68 ? tones[0] : (strong > 0.42 ? tones[1] : tones[2]);
		seen = (strong > 0.68 ? 1.0 : (strong > 0.42 ? 0.6 : 0.22)) * reach * (1.0 - thin);
		// Motes drift up in it.
		if (hash(vec2(floor(on.x * pixels), floor(on.y * pixels - time * 5.0))) > 0.988) {
			color = vec3(1.0);
			seen = 1.0;
		}
	} else if (made_of == 2) {
		float drift = time * sinks;
		float body = noise(vec2(on.x * 2.0, on.y * 1.3 + drift)) * 0.6 + noise(vec2(on.x * 4.6 + 3.0, on.y * 3.1 + drift * 1.7)) * 0.4;
		// Its hem and its top are in tatters.
		body -= foot > 0.0 && !lid ? max(0.3 - high, 0.0) * 1.3 : 0.0;
		body -= top > 0.0 && !lid ? max(high - 0.68, 0.0) * 1.3 : 0.0;
		body -= max(0.75 - to_end, 0.0) * 0.5;
		if (body < 0.33 + thin * 0.3 || lid) {
			discard;
		}
		color = body < 0.37 ? tones[0] : (body < 0.45 ? tones[1] : (body < 0.6 ? tones[2] : tones[3]));
		if (body > 0.5 && hash(floor(on * pixels)) > 0.992) {
			color = tones[0];
		}
	} else if (made_of == 3) {
		if (lid) {
			discard;
		}
		float lane = on.x * 2.4 + sin(on.y * 1.6 + time * 2.0) * 0.16;
		float column = floor(lane);
		float run = on.y * 0.55 - time * (1.6 + 1.2 * hash(vec2(column, 2.0))) + hash(vec2(column, 1.0)) * 9.0;
		float dash = fract(run);
		bool line = abs(fract(lane) - 0.5) < 0.16 && dash < 0.5 && hash(vec2(column, floor(run))) > 0.3 - thin * 0.3;
		if (!line) {
			discard;
		}
		color = dash > 0.4 ? tones[0] : (dash > 0.22 ? tones[1] : tones[2]);
		seen = 0.3 + dash * 1.6;
	} else if (made_of == 5) {
		if (lid) {
			discard;
		}
		float column = floor(on.x * 3.0);
		float run = on.y * 1.25 - time * 3.0 + hash(vec2(column, 1.0)) * 5.0;
		float lick = noise(vec2(on.x * 4.6, run)) * 0.6 + noise(vec2(on.x * 10.0, run * 2.1)) * 0.4;
		// It is whole at its foot and torn open towards the top of the wall.
		lick += (foot > 0.0 ? max(0.5 - high, 0.0) * 0.5 : 0.0) - (top > 0.0 ? high * 0.42 : 0.0);
		lick -= max(0.8 - to_end, 0.0) * (0.25 + 0.5 * high);
		if (lick < 0.34) {
			discard;
		}
		color = lick > 0.74 ? tones[0] : (lick > 0.58 ? tones[1] : (lick > 0.44 ? tones[2] : tones[3]));
	} else {
		if (lid) {
			discard;
		}
		float column = floor(on.x * pixels);
		float fall = fract(hash(vec2(column, 9.0)) + time * 1.9 + on.y * 0.42);
		if (hash(vec2(column, 4.0)) < 0.58 || fall > 0.24) {
			discard;
		}
		color = fall < 0.06 ? tones[0] : tones[1];
	}
	if (seen < 1.0 && !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, seen)) {
		discard;
	}
	ALBEDO = for_screen(color);
}
