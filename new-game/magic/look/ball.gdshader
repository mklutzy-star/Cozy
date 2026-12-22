shader_type spatial;
render_mode cull_back, specular_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/look/look.gdshaderinc"
// The ball itself, with whatever is in it. Earth makes a small world of it: ground, with
// a sea where there is water, green where there is life, snow where it is cold and glowing
// cracks where it is hot. Without earth it is a drop, a bush, a hot heart, a light or a
// shadow. Light gives it a day side and dark a night side, always as you see it.

// How much of each there is, from 0 to 1 together.
uniform float fire = 0.0;
uniform float earth = 0.0;
uniform float water = 0.0;
uniform float nature = 0.0;
uniform float wind = 0.0;
uniform float bright = 0.0;
uniform float dark = 0.0;

const vec3 NIGHT_WAY = vec3(0.80, -0.46, 0.38);

varying vec3 spot;
varying flat vec3 facet;
varying flat vec3 eye;
varying flat vec3 night_way;
varying flat vec3 mouth;
varying flat float own;
varying flat float pixels;

// How far out the ground is in this direction.
float ground(vec3 way, float which, vec3 peak, float rough) {
	vec3 at = way * 1.55 + vec3(4.2, 1.3, 2.2) + which * 3.7;
	float high = noise3(at) * 0.57 + noise3(at * 2.03 + 7.0) * 0.29 + noise3(at * 4.1) * 0.14;
	high = floor(high * 13.0) / 13.0 * 0.6 + high * 0.4;
	high = 0.87 + (high - 0.5) * rough;
	if (peak.y > 0.0) {
		float foot = acos(clamp(dot(way, peak), -1.0, 1.0)) / 0.52;
		if (foot < 1.0) {
			high = max(high, 0.89) + (1.0 - foot) * 0.3 - max(0.24 - foot, 0.0) * 0.9;
		}
	}
	return high;
}

void vertex() {
	own = floor(INSTANCE_CUSTOM.x * 53.0);
	vec3 way = normalize(VERTEX);
	facet = NORMAL;
	NORMAL = way;
	pixels = grid(length(MODEL_MATRIX[0].xyz));
	mat3 turned = mat3(normalize(MODELVIEW_MATRIX[0].xyz), normalize(MODELVIEW_MATRIX[1].xyz), normalize(MODELVIEW_MATRIX[2].xyz));
	eye = -normalize(MODELVIEW_MATRIX[3].xyz) * turned;
	night_way = normalize(NIGHT_WAY) * turned;
	// A hot heart under grass or sea comes out as a volcano.
	mouth = fire > 0.0 && earth > 0.0 && water + nature > 0.0 ? normalize(vec3(0.35, 0.8, 0.5)) : vec3(0.0);
	float far = 0.68;
	if (earth > 0.0) {
		far = ground(way, own, mouth, water + nature > 0.0 ? 0.6 : 0.5);
		if (water > 0.0) {
			far = max(far, 0.86 + 0.05 * (water - earth) / (water + earth));
		}
	} else if (water > 0.0) {
		vec3 swell = way * vec3(5.0, 6.3, 5.4) + own;
		bool cold = wind > 0.0 && fire <= 0.0;
		far = 0.86 * (1.0 + (cold ? 0.02 * (sin(swell.x) + sin(swell.y)) : 0.05 * (sin(swell.x + TIME * 4.0) + sin(swell.y - TIME * 5.1) + sin(swell.z + TIME * 3.4)) / 1.6));
	} else if (nature > 0.0) {
		far = 0.72 * (0.9 + 0.24 * noise3(way * 3.1 + own));
	} else if (fire + bright + dark <= 0.0) {
		far = 0.34;
	}
	spot = way * far;
	VERTEX = spot;
}

void fragment() {
	vec3 way = normalize(spot);
	vec3 at = (floor(way * pixels) + 0.5) / pixels;
	way = normalize(at);
	float facing = dot(way, eye);
	float time = stepped(TIME, 12.0);
	vec3 flat_out = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	flat_out *= sign(dot(flat_out, VIEW));
	vec3 out_to = flat_out;
	float tint = hash3(facet * 9.0 + own);
	bool cold = water > 0.0 && wind > 0.0 && fire <= 0.0;
	// Only what this mix needs is worked out, because a big one can fill the screen.
	float patchy = 0.5;
	float grain = 0.5;
	float vein = 1.0;
	if (earth + nature + dark > 0.0) {
		patchy = noise3(at * 3.0 + 9.0 + own) * 0.7 + noise3(at * 6.1 + 2.0) * 0.3;
	}
	if (earth > 0.0) {
		grain = noise3(at * 11.0 + own);
	}
	if (cold || (earth > 0.0 && fire + bright > 0.0) || (nature > 0.0 && fire > 0.0)) {
		vein = min(abs(noise3(at * 2.9 + own) - 0.5), abs(noise3(at * 3.3 + 17.0 + own) - 0.5));
	}
	vec3 color = vec3(0.0);
	vec3 shine = vec3(0.0);
	bool orb = false;
	if (earth > 0.0) {
		float high = ground(way, own, mouth, water + nature > 0.0 ? 0.6 : 0.5);
		float sea = water > 0.0 ? 0.86 + 0.05 * (water - earth) / (water + earth) : 0.0;
		float hot = mouth.y > 0.0 ? 1.0 - acos(clamp(dot(way, mouth), -1.0, 1.0)) / 0.52 : 0.0;
		if (high < sea) {
			float deep = sea - high + (noise3(at * vec3(4.0, 9.0, 4.0) + vec3(0.0, time * 0.4, 0.0)) - 0.5) * 0.05;
			out_to = normalize(NORMAL);
			if (cold) {
				color = vein < 0.025 ? vec3(0.95, 0.99, 1.0) : (deep > 0.06 ? vec3(0.42, 0.66, 0.85) : vec3(0.62, 0.83, 0.94));
			} else {
				color = deep < 0.012 ? vec3(0.90, 0.97, 1.0) : (deep < 0.05 ? vec3(0.55, 0.80, 0.93) : (deep < 0.12 ? vec3(0.42, 0.69, 0.88) : vec3(0.24, 0.47, 0.70)));
			}
		} else {
			color = tint < 0.33 ? vec3(0.59, 0.55, 0.50) : (tint < 0.66 ? vec3(0.52, 0.48, 0.45) : vec3(0.66, 0.62, 0.55));
			if (fire > 0.0 && (mouth.y <= 0.0 || hot > 0.1)) {
				color = tint < 0.33 ? vec3(0.29, 0.25, 0.26) : (tint < 0.66 ? vec3(0.36, 0.31, 0.30) : vec3(0.24, 0.22, 0.24));
			} else if (patchy > 0.56) {
				color = mix(color, vec3(0.64, 0.48, 0.31), 0.6);
			}
			if (wind > 0.0 && water + nature <= 0.0) {
				float dune = sin((at.y + 0.12 * patchy) * 34.0);
				color = mix(color, dune > 0.3 ? vec3(0.90, 0.76, 0.52) : vec3(0.80, 0.65, 0.42), 0.75);
			}
			if (water > 0.0 && high < sea + 0.03 && hot < 0.1) {
				color = tint > 0.5 ? vec3(0.88, 0.79, 0.58) : vec3(0.82, 0.72, 0.50);
			} else if (nature > 0.0 && hot < 0.12 && patchy < (water > 0.0 ? 0.74 : 0.62)) {
				color = grain > 0.62 ? vec3(0.60, 0.77, 0.36) : (grain > 0.36 ? vec3(0.46, 0.67, 0.29) : vec3(0.36, 0.56, 0.24));
			}
			if (cold && (way.y > 0.3 - 0.5 * patchy || high > sea + 0.08)) {
				color = grain > 0.4 ? vec3(0.96, 0.98, 1.0) : vec3(0.84, 0.91, 0.97);
			}
			color *= 0.9 + 0.2 * step(0.5, grain);
			if (fire > 0.0) {
				float wide = mouth.y > 0.0 ? 0.05 * smoothstep(0.05, 0.4, hot) : 0.075;
				float beat = 0.85 + 0.15 * sin(time * 3.0 + own);
				if (vein < wide || hot > 0.7) {
					shine = (vein < wide * 0.45 || hot > 0.8 ? vec3(1.0, 0.86, 0.45) : vec3(1.0, 0.48, 0.14)) * beat;
					color = vec3(0.0);
				} else if (vein < wide * 1.5) {
					color = vec3(0.42, 0.18, 0.12);
				}
			} else if (bright > 0.0 && water + nature + wind <= 0.0) {
				shine = vein < 0.04 ? vec3(1.0, 0.90, 0.55) : color * 0.25;
			}
		}
	} else if (water > 0.0) {
		out_to = normalize(NORMAL);
		float swirl = noise3(at * 4.0 + vec3(0.0, time * 0.5, time * 0.3) + own) - 0.5;
		if (cold) {
			out_to = flat_out;
			color = vein < 0.028 ? vec3(0.96, 1.0, 1.0) : (tint > 0.72 ? vec3(0.80, 0.93, 1.0) : (tint > 0.3 ? vec3(0.57, 0.80, 0.94) : vec3(0.42, 0.67, 0.87)));
			shine = color * 0.2;
		} else {
			color = facing < 0.42 ? vec3(0.86, 0.95, 1.0) : (facing + swirl * 0.7 < 0.78 ? vec3(0.45, 0.72, 0.89) : vec3(0.26, 0.50, 0.74));
			if (fire > 0.0 && facing > 0.42) {
				float warm = facing + swirl * 0.09 + 0.012 * sin(time * 4.0);
				color = facing < 0.62 ? vec3(0.47, 0.73, 0.88) : (warm > 0.955 ? vec3(1.0, 0.95, 0.74) : (warm > 0.89 ? vec3(1.0, 0.77, 0.42) : (warm > 0.80 ? vec3(0.94, 0.58, 0.36) : vec3(0.66, 0.60, 0.70))));
			}
			color = dot(way, normalize(eye + vec3(-0.45, 0.62, 0.1))) > 0.975 ? vec3(1.0) : color;
			shine = color * 0.55;
			color *= 0.55;
		}
	} else if (nature > 0.0) {
		float leaf = noise3(at * 11.0 + own) * 0.7 + patchy * 0.3;
		color = leaf > 0.62 ? vec3(0.62, 0.80, 0.36) : (leaf > 0.45 ? vec3(0.44, 0.65, 0.28) : (leaf > 0.3 ? vec3(0.33, 0.52, 0.22) : vec3(0.21, 0.36, 0.16)));
		if (fire > 0.0) {
			color = mix(vec3(dot(color, vec3(0.33))), color, 0.35) * 0.62;
			if (vein < 0.045) {
				shine = vein < 0.02 ? vec3(1.0, 0.84, 0.42) : vec3(1.0, 0.46, 0.14);
			}
		}
	} else {
		orb = true;
		float rough = noise3(at * 4.6 - vec3(0.0, time * (fire > 0.0 ? 1.7 : 0.25), 0.0) + own) - 0.5;
		float heart = facing + rough * 0.6;
		if (bright > 0.0 && dark > 0.0) {
			heart = facing + rough * 0.1;
			shine = heart > 0.50 ? vec3(0.05, 0.03, 0.11) : (heart > 0.36 ? vec3(0.14, 0.08, 0.28) : (heart > 0.22 ? vec3(1.0, 0.80, 0.38) : vec3(1.0, 0.98, 0.86)));
		} else if (dark > 0.0 && fire > 0.0) {
			shine = heart > 0.7 ? vec3(0.05, 0.03, 0.12) : (heart > 0.45 ? vec3(0.16, 0.08, 0.32) : (heart > 0.25 ? vec3(0.42, 0.21, 0.74) : vec3(1.0, 0.49, 0.21)));
		} else if (dark > 0.0) {
			shine = heart > 0.62 ? vec3(0.03, 0.02, 0.08) : (heart > 0.40 ? vec3(0.08, 0.045, 0.18) : (heart > 0.24 ? vec3(0.21, 0.11, 0.43) : vec3(0.62, 0.44, 1.0)));
		} else if (bright > 0.0) {
			shine = heart > 0.80 ? vec3(1.0) : (heart > 0.5 ? vec3(1.0, 0.98, 0.86) : (heart > 0.26 ? vec3(1.0, 0.92, 0.60) : vec3(1.0, 0.80, 0.34)));
		} else if (fire > 0.0) {
			shine = heart > 0.88 ? vec3(1.0, 0.96, 0.75) : (heart > 0.62 ? vec3(1.0, 0.80, 0.36) : (heart > 0.32 ? vec3(1.0, 0.55, 0.18) : vec3(0.89, 0.29, 0.12)));
		} else {
			shine = heart > 0.5 ? vec3(1.0, 1.0, 0.98) : vec3(0.84, 0.88, 0.88);
		}
	}
	if (orb && bright <= 0.0 && fire + dark > 0.0) {
		float ragged = noise3(at * 7.0 - vec3(0.0, time * 2.2, 0.0)) * 0.62;
		if (facing < ragged - 0.06) {
			discard;
		}
	}
	if (!orb) {
		if (bright > 0.0) {
			shine += color * 0.3 * vec3(1.15, 1.05, 0.8);
		}
		if (dark > 0.0) {
			float border = bright > 0.0 ? 0.02 : 0.24 - 0.55 * min(0.5, dark);
			float into = dot(way, night_way) + (patchy - 0.5) * 0.3 - border;
			if (into > 0.0) {
				bool deep = into > 0.3;
				vec3 dim = deep ? vec3(0.17, 0.12, 0.33) : vec3(0.40, 0.30, 0.66);
				color = color * dim + (deep ? vec3(0.05, 0.028, 0.12) : vec3(0.02, 0.01, 0.05));
				shine *= deep ? vec3(0.45, 0.3, 0.6) : vec3(0.7, 0.55, 0.8);
				shine += color * 0.45;
				if (hash3(floor(way * pixels) + 3.0 + own) > 0.985) {
					shine = earth + nature > 0.0 ? vec3(1.0, 0.86, 0.52) : vec3(0.86, 0.80, 1.0);
				}
			}
		}
	}
	NORMAL = out_to;
	// As dark as everything else in the light of the day.
	ALBEDO = for_screen(color * 0.74);
	EMISSION = for_screen(shine);
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.45, 1.0, smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION) / PI;
}
