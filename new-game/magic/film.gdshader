shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/ward.gdshaderinc"
// The skin of a soap bubble: clear in the middle, with colours that swirl and
// drain round the edge, and a window shining in it. Its mesh is a ball one
// metre in radius.

uniform float wide = 1.0;
// The colours go out of a film as it wears thin, and then it is black.
uniform float thin = 0.0;
// How much of it has gone, from 0 to 1, starting from the side `hole` is on.
uniform float burst = 0.0;
uniform vec3 hole = vec3(0.0, 1.0, 0.0);
// How far it trails behind when it moves, in metres.
uniform vec3 lag = vec3(0.0);
uniform float wobble = 0.035;

const vec3 TONES[5] = vec3[5](vec3(1.0, 0.77, 0.88), vec3(1.0, 0.93, 0.68), vec3(0.72, 0.97, 0.86), vec3(0.66, 0.85, 1.0), vec3(0.83, 0.74, 1.0));

varying vec3 way;

void vertex() {
	way = normalize(VERTEX);
	float swell = sin(way.x * 3.1 + TIME * 2.3) + sin(way.y * 3.7 - TIME * 2.9) + sin(way.z * 3.3 + TIME * 2.0);
	float dent = 0.0;
	for (int n = 0; n < 4; n++) {
		float age = touches[n].w;
		if (force[n] > 0.0 && age < 1.2) {
			dent += force[n] * exp(-age * 4.0) * cos(age * 19.0) * smoothstep(0.3, 1.0, dot(way, normalize(touches[n].xyz)));
		}
	}
	float behind = 0.5 + 0.5 * dot(way, normalize(lag + vec3(0.0, 0.00001, 0.0)));
	VERTEX = way * wide * (1.0 + wobble * 0.34 * swell - 0.2 * dent) + lag * behind * behind;
}

// A window with a bar across it both ways, bent by the ball it shines in.
bool window(vec2 at, vec2 middle, vec2 half_size) {
	vec2 off = at - middle;
	off.x += off.y * middle.y * 0.9;
	off.y += off.x * middle.x * 0.9;
	return abs(off.x) < half_size.x && abs(off.y) < half_size.y && min(abs(off.x), abs(off.y)) > 0.014;
}

void fragment() {
	float from_hole = acos(clamp(dot(way, normalize(hole)), -1.0, 1.0)) / PI + (hash(floor(way.xy * 9.0) + floor(way.z * 9.0)) - 0.5) * 0.1;
	if (burst > 0.0 && from_hole < burst * 1.15) {
		discard;
	}
	vec3 out_to = normalize(NORMAL);
	float rim = 1.0 - abs(dot(out_to, normalize(VIEW)));
	vec3 cell = (floor(way * 26.0) + 0.5) / 26.0;
	float time = stepped(TIME, 10.0);
	float swirl = noise(vec2(cell.x * 2.3 + cell.z * 1.9 + time * 0.25, cell.y * 3.0 - time * 0.3));
	float fine = noise(vec2(cell.z * 5.0 - cell.x * 3.0, cell.y * 7.0 + time * 0.4));
	float thick = cell.y * 0.7 + swirl * 0.9 + fine * 0.3 + rim * 0.7;
	vec3 tone = TONES[int(fract(thick) * 4.999)];
	float solid = smoothstep(0.42, 0.95, rim) * 0.85 + (fract(thick * 2.5) < 0.22 ? 0.1 : 0.0) + 0.02;
	if (swirl < thin * 1.25 - 0.1) {
		tone = vec3(0.13, 0.12, 0.2);
		solid *= 0.55;
	}
	float ring = rings(way * wide, 2.4, 1.2);
	solid = max(solid, ring);
	if (FRONT_FACING) {
		if (window(out_to.xy, vec2(-0.5, 0.5), vec2(0.12, 0.16))) {
			solid = 0.95;
			tone = vec3(1.0);
		} else if (window(out_to.xy, vec2(0.52, -0.5), vec2(0.07, 0.09))) {
			solid = 0.6;
			tone = vec3(1.0);
		}
	} else {
		solid *= 0.6;
	}
	if (ring > 0.5 || rim > 0.93 || burst > 0.0 && from_hole < burst * 1.15 + 0.08) {
		tone = vec3(1.0);
		solid = max(solid, 0.9);
	}
	if (!shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, solid)) {
		discard;
	}
	ALBEDO = for_screen(tone);
}
