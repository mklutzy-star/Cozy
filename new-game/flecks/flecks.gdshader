shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;
// An effect in the pixel style: squares that lie on one grid, in flat tones, drawn anew
// twelve times a second. Where a square is, how wide and which tone, all follows from how
// it begins and from the time, so nothing has to be worked out for it anywhere else.
//
// What each square brings along (Flecks puts it there):
//   MODEL_MATRIX[0]  its speed
//   MODEL_MATRIX[1]  how long it lives, when it is born, how much the air slows it
//   MODEL_MATRIX[2]  how hard it is pulled down, when it lands, how much it springs back
//   MODEL_MATRIX[3]  where it begins, from the middle of the effect
//   COLOR            how many pixels wide at first and at last, its row in the palette with
//                    a tenth of two more than how many tones it darkens, and the tone it begins with
//   INSTANCE_CUSTOM  how wide it winds, how often a second, where in that it begins, and KIND
// A bolt has other things in the first and the last: see `along_bolt`. So does what runs along
// the lines of a magnet: see `along_field`.

const float PIXEL = 0.04;
/// Flecks this far apart in depth are on the same grid.
const float SLAB = 2.0;
/// Nearer to the eye than this they get smaller, so that none is ever seen bigger than from
/// here, and nothing that flies past the camera hides what is going on.
const float NEAR = 2.4;
/// The grid itself is never nearer than this, also when the middle of the effect is behind
/// the eye, so that no pixel gets huge.
const float NEAREST = 1.2;

const int PICTURE = 15;
/// A square that is lit from above. The pictures come after it.
const int LIT = 1;
/// These are puffs of a cloud, which is lighter at its top than at its foot.
const int LAST_PUFF = 4;
const int LIES = 16;
const int WHIRLS = 32;
const int IS_RIM = 64;
const int BOLT = 128;
const int GOES_ON = 256;
const int WEARS = 512;
const int CRAWLS = 1024;
const int FIELD = 2048;

uniform float now = 0.0;
uniform float drawings = 12.0;
uniform sampler2D palette : filter_nearest, repeat_disable;
uniform sampler2D pictures : filter_nearest, repeat_disable;
uniform bool is_solid = false;

/// Where the middle of the effect is, how it is turned, and how fast it goes now.
instance uniform vec3 middle = vec3(0.0);
instance uniform vec4 turned = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform vec3 going = vec3(0.0);
/// Where a bolt ends, from the middle.
instance uniform vec3 far_end = vec3(0.0, 0.0, 1.0);
instance uniform float born = 0.0;
instance uniform float ends = 1000000.0;
/// By then the last of it is gone, however long it would have lived.
instance uniform float all_gone = 1000000.0;

/// How many pixels wide, its picture, its tone and its row.
varying flat vec4 look;
/// How far it has worn away, a number of its own, and 1 for a rim.
varying flat vec3 state;
varying vec2 spot;

vec3 for_screen(vec3 color) {
	return OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
}

float dice(float a, float b) {
	return fract(sin(dot(vec2(a, b), vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 dice3(float a, float b) {
	return vec3(dice(a, b), dice(a + 17.3, b), dice(a + 41.7, b)) * 2.0 - 1.0;
}

vec3 turn_by(vec4 turn, vec3 at) {
	return at + 2.0 * cross(turn.xyz, cross(turn.xyz, at) + turn.w * at);
}

vec2 spin(vec2 at, float angle) {
	return vec2(at.x * cos(angle) - at.y * sin(angle), at.x * sin(angle) + at.y * cos(angle));
}

/// How far something has come after `t` seconds that begins at 1 m/s and is slowed by the air.
float gone(float drag, float t) {
	return drag > 0.01 ? (1.0 - exp(-drag * t)) / drag : t;
}

/// A line with kinks in it.
vec3 zigzag(float at, float seed) {
	return mix(dice3(floor(at), seed), dice3(floor(at) + 1.0, seed), fract(at));
}

/// The same to the sides only, so that a bolt never turns back.
vec3 aside(float at, float seed, vec3 ahead) {
	vec3 off = zigzag(at, seed);
	return off - ahead * dot(off, ahead) * 0.85;
}

/// `one` holds how far along it is, how far along its fork begins, and how long that fork is.
/// `other` holds how far it goes astray, how many kinks it has, and which line it is.
vec3 along_bolt(vec3 one, vec3 other, vec3 to, float drawing) {
	float seed = other.z * 13.7 + drawing * 5.31 + fract(born) * 7.7;
	float main_seed = drawing * 5.31 + fract(born) * 7.7;
	float astray = other.x * clamp(length(to) * 0.35, 0.3, 1.6);
	vec3 ahead = normalize(to);
	if (one.z <= 0.0) {
		return to * one.x + aside(one.x * other.y, seed, ahead) * astray * min(1.0, min(one.x, 1.0 - one.x) * 6.0);
	}
	vec3 from = to * one.y + aside(one.y * other.y, main_seed, ahead) * astray * min(1.0, min(one.y, 1.0 - one.y) * 6.0);
	vec3 way = normalize(ahead + dice3(other.z, seed) * 1.1);
	return from + (way * length(to) * one.z + aside(one.x * other.y * 0.5, seed + 3.0, way) * astray * 0.6) * one.x;
}

/// Runs over the ground from one spot to another, somewhere within `other.x`.
vec3 along_crawl(vec3 one, vec3 other, float drawing) {
	float seed = other.z * 13.7 + drawing * 3.17 + fract(born) * 7.7;
	float angle = dice(seed, 1.0) * TAU;
	vec2 from = vec2(cos(angle), sin(angle)) * other.x * sqrt(dice(seed, 2.0)) * 0.8;
	float way = angle + 2.0 + dice(seed, 3.0) * 2.5;
	vec2 to = from + vec2(cos(way), sin(way)) * one.z * (0.6 + 0.6 * dice(seed, 4.0));
	vec3 kink = zigzag(one.x * other.y, seed) * 0.13 * min(1.0, min(one.x, 1.0 - one.x) * 4.0);
	vec2 at = mix(from, to, one.x);
	at *= min(1.0, other.x / max(length(at), 0.001));
	return vec3(at.x + kink.x, 0.02 + 0.05 * abs(kink.y) * 3.0, at.y + kink.z);
}

/// The lines that a magnet has: out at its top, round, and in again at its foot. `one` holds
/// how far along such a line it is, and how many times a second it runs all along it. `other`
/// holds how far out the line goes, which way that is, and how many times taller it is.
vec3 along_field(vec3 one, vec3 other, float clock) {
	float down = mix(0.5, 2.64, fract(one.x + one.y * clock));
	float way = other.y + 0.07 * sin(clock * 1.9 + other.y * 5.0);
	float far = other.x * (1.0 + 0.05 * sin(clock * 2.6 + other.y * 3.0)) * sin(down) * sin(down);
	return vec3(cos(way) * sin(down), cos(down) * other.z, sin(way) * sin(down)) * far;
}

void vertex() {
	int kind = int(INSTANCE_CUSTOM.w + 0.5);
	float id = float(INSTANCE_ID);
	float own = dice(id, 3.1);
	vec3 speed = MODEL_MATRIX[0].xyz;
	vec3 at = MODEL_MATRIX[3].xyz;
	float lives = MODEL_MATRIX[1].x;
	float begins = MODEL_MATRIX[1].y;
	float drag = MODEL_MATRIX[1].z;
	float pulled = MODEL_MATRIX[2].x;
	float lands = MODEL_MATRIX[2].y;
	float springs = MODEL_MATRIX[2].z;

	float clock = floor((now - born) * drawings + 0.01) / drawings;
	float t = clock - begins;
	float turn = 0.0;
	bool is_there = t > -0.001;
	if ((kind & GOES_ON) != 0) {
		turn = floor(max(t, 0.0) / lives);
		is_there = is_there && born + begins + turn * lives < ends;
		t -= turn * lives;
	}
	t = max(t, 0.0);
	float age = clamp(t / lives, 0.0, 1.0);
	is_there = is_there && age < 0.999;

	if ((kind & FIELD) != 0) {
		at = turn_by(turned, along_field(speed, at, clock));
	} else if ((kind & (BOLT | CRAWLS)) != 0) {
		float drawing = floor(clock * drawings + 0.01);
		if ((kind & BOLT) != 0 && (kind & GOES_ON) != 0) {
			// One that stays keeps its line, and its squares run along it.
			drawing = 0.0;
			speed.x = fract(speed.x + clock * 0.3);
		}
		at = (kind & BOLT) != 0 ? along_bolt(speed, at, far_end, drawing) : turn_by(turned, along_crawl(speed, at, drawing));
	} else {
		if (turn > 0.5 && dot(speed, speed) > 0.0001 && (kind & WHIRLS) == 0) {
			// What moves doesn't begin at the same place every time.
			float round_it = dice(id, turn) * TAU;
			at.xz = spin(at.xz, round_it);
			speed.xz = spin(speed.xz, round_it);
		}
		speed = turn_by(turned, speed);
		vec3 from = turn_by(turned, at);
		bool can_land = abs(turned.x) + abs(turned.z) < 0.01;
		float until = can_land ? min(t, lands) : t;
		float way = gone(drag, until);
		at = from + speed * way;
		at.y -= pulled * (drag > 0.01 ? (until - way) / drag : 0.5 * until * until);
		if (can_land && t > lands) {
			float left = t - lands;
			vec3 fast = speed * exp(-drag * lands);
			fast.y -= pulled * way;
			float up = -fast.y * springs;
			float air = pulled > 0.01 ? min(left, 2.0 * up / pulled) : 0.0;
			at += vec3(fast.x * 0.5 * air, up * air - 0.5 * pulled * air * air, fast.z * 0.5 * air);
		}
		// A whirl that goes on turns as one, so that its stripes stay whole.
		float angle = INSTANCE_CUSTOM.z + TAU * INSTANCE_CUSTOM.y * ((kind & WHIRLS) != 0 && (kind & GOES_ON) != 0 ? clock : t);
		if ((kind & WHIRLS) != 0) {
			// Round and round the middle, wider the higher it is.
			at.xz = spin(at.xz, angle) * (1.0 + INSTANCE_CUSTOM.x * max(at.y, 0.0));
		} else if (INSTANCE_CUSTOM.x > 0.0) {
			vec3 ahead = length(speed) > 0.01 ? normalize(speed) : vec3(0.0, 1.0, 0.0);
			vec3 side = normalize(cross(ahead, abs(ahead.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
			at += (side * cos(angle) + cross(side, ahead) * sin(angle)) * INSTANCE_CUSTOM.x * smoothstep(0.0, 0.5, age);
		}
	}
	// What it leaves behind stays where it was, while the effect itself moves on.
	at -= going * max(now - born - begins - turn * lives, 0.0) * step(0.0001, dot(going, going));

	vec3 world = middle + at;
	float small = clamp((all_gone - now) * 3.0, 0.0, 1.0);
	if ((kind & LIES) == 0) {
		small *= clamp(-(VIEW_MATRIX * vec4(world, 1.0)).z / NEAR, 0.0, 1.0);
	}
	float wide = floor(mix(COLOR.x, COLOR.y, age) * small + 0.5);
	if ((kind & BOLT) != 0 && int(clock * drawings + 0.01) % 2 == 1) {
		wide = max(wide - 1.0, 1.0);
	}
	is_there = is_there && wide > 0.5;
	bool rim = (kind & IS_RIM) != 0;
	float darker = fract(COLOR.z) * 10.0 - 2.0;
	float tone = COLOR.w + darker * age;
	int which = kind & PICTURE;
	bool is_puff = which > LIT && which <= LAST_PUFF;
	if (is_puff) {
		tone -= clamp((at.y - 0.7) * 0.6, -0.8, 0.8);
	}
	look = vec4(wide, float(which), tone, floor(COLOR.z));
	state = vec3((kind & WEARS) != 0 ? smoothstep(0.35, 1.0, age) : 0.0, own, rim ? 1.0 : 0.0);
	if (rim) {
		wide += 2.0;
		// What is thin has no room for a rim.
		is_there = is_there && state.x < 0.3 && wide > 4.5;
	}
	float size = wide * PIXEL;
	spot = VERTEX.xy + 0.5;
	spot.y = 1.0 - spot.y;
	if (is_solid) {
		float tumble = min(t, lands) * (4.0 + own * 9.0) + own * 40.0;
		vec3 axis = normalize(dice3(id, 7.7) + vec3(0.001));
		vec4 rolled = vec4(axis * sin(tumble * 0.5), cos(tumble * 0.5));
		vec3 facing = turn_by(rolled, NORMAL);
		float light = dot(facing, normalize(vec3(-0.45, 0.8, -0.35)));
		look.z = tone + (light > 0.45 ? 0.0 : (light > -0.25 ? 1.0 : 2.0));
		world += turn_by(rolled, VERTEX * vec3(1.0, 0.8, 0.9)) * size + vec3(0.0, size * 0.35, 0.0);
		VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	} else if ((kind & LIES) != 0) {
		// On the ground all effects share one grid. On a wall it begins in the middle.
		bool on_wall = abs(turned.x) + abs(turned.z) > 0.01;
		vec3 along = on_wall ? turn_by(turned, vec3(1.0, 0.0, 0.0)) : vec3(1.0, 0.0, 0.0);
		vec3 across = on_wall ? turn_by(turned, vec3(0.0, 0.0, 1.0)) : vec3(0.0, 0.0, 1.0);
		vec3 off = cross(across, along);
		vec3 origin = on_wall ? middle : vec3(0.0);
		world -= origin;
		vec2 low = floor((vec2(dot(world, along), dot(world, across)) - size * 0.5) / PIXEL + 0.5) * PIXEL;
		world = origin + along * (low.x + spot.x * size) + across * (low.y + spot.y * size) + off * (dot(world, off) + 0.012 + (rim ? 0.0 : 0.004 - tone * 0.0008));
		VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	} else {
		vec3 seen = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
		// One right in front of the eye would hide everything.
		is_there = is_there && seen.z < -0.7;
		vec3 mid = (VIEW_MATRIX * vec4(middle, 1.0)).xyz;
		mid.z = min(mid.z, -NEAREST);
		float slab = min(mid.z + floor((seen.z - mid.z) / SLAB + 0.5) * SLAB, -NEAREST);
		float nearer = seen.z / slab;
		vec2 anchor = mid.xy * slab / mid.z;
		vec2 low = floor((seen.xy / nearer - anchor - size * 0.5) / PIXEL + 0.5) * PIXEL + anchor;
		vec3 corner = vec3((low + vec2(spot.x, 1.0 - spot.y) * size) * nearer, seen.z);
		// The light ones are in front of the dark ones, and a rim is behind what it belongs to.
		float forward = rim ? (is_puff ? -0.9 : -0.35) : 0.05 * (3.0 - tone) + own * 0.02;
		VERTEX = corner * (1.0 - forward / max(-seen.z, 0.3));
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
	if (!is_there) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	}
}

int picture_at(int which, ivec2 cell) {
	if (cell.x < 0 || cell.y < 0 || cell.x > 7 || cell.y > 7) {
		return 0;
	}
	return int(texelFetch(pictures, ivec2(which * 8 + cell.x, cell.y), 0).r * 255.0 + 0.5);
}

void fragment() {
	float wide = look.x;
	int which = int(look.y + 0.5);
	int tone = int(floor(look.z + 0.5));
	bool rim = state.z > 0.5;
	vec2 cell;
	if (rim) {
		cell = floor(spot * (wide + 2.0));
		if (which > LIT) {
			ivec2 at = ivec2(floor((cell - 0.5) * 8.0 / wide));
			int by = max(1, int(8.0 / wide));
			if (picture_at(which, at + ivec2(by, 0)) + picture_at(which, at - ivec2(by, 0)) + picture_at(which, at + ivec2(0, by)) + picture_at(which, at - ivec2(0, by)) == 0) {
				discard;
			}
		} else {
			// Without its corners.
			vec2 out_to = abs(cell - (wide + 1.0) * 0.5);
			if (min(out_to.x, out_to.y) > (wide + 1.0) * 0.5 - 0.5) {
				discard;
			}
		}
		tone = 4;
	} else {
		cell = floor(spot * wide);
		if (which > LIT) {
			int there = picture_at(which, ivec2(floor(spot * 8.0)));
			if (there == 0) {
				discard;
			}
			tone += there - 2;
		} else if (which == LIT && wide > 2.5) {
			tone += cell.y < wide * 0.25 ? -1 : (cell.y >= wide * 0.75 ? 1 : 0);
		}
		tone = clamp(tone, -1, 3);
	}
	if (state.x > 0.0) {
		// It goes from its edge inwards, and not evenly.
		float edge = min(length((cell + 0.5) / wide - 0.5) * 2.0, 1.2);
		if (1.05 - edge * 0.55 + (dice(cell.x + state.y * 50.0, cell.y) - 0.5) * 0.7 < state.x * 1.35) {
			discard;
		}
	}
	ALBEDO = for_screen(texelFetch(palette, ivec2(tone + 1, int(look.w + 0.5)), 0).rgb);
}
