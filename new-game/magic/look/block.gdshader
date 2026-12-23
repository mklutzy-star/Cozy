shader_type spatial;
render_mode cull_back, specular_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/look/look.gdshaderinc"
// What a spell is made of where it is not a ball: the stones of a wall and what shows in
// their joints, ice and its crystals, a hedge, or mud. Its pattern is laid out in the wall
// and not in the piece, so that it goes on from one piece to the next. What else is in the
// spell shows on it: moss, snow, running water, glowing joints, veins of light, and night.

// How much of each there is, from 0 to 1 together.
uniform float fire = 0.0;
uniform float earth = 0.0;
uniform float water = 0.0;
uniform float nature = 0.0;
uniform float wind = 0.0;
uniform float bright = 0.0;
uniform float dark = 0.0;
// 0 for stones, 1 for ice, 2 for leaves and 3 for mud.
uniform int made_of = 0;
// How far leaves and mud bulge, in radii.
uniform float bulge = 0.0;
// Where the piece is in its wall and how much room it has there, both in radii.
instance uniform vec3 place = vec3(0.0);
instance uniform vec3 room = vec3(1.9, 1.9, 1.7);
// 1 for a piece at the left end of its wall, at its right end, on the ground and at the
// top. Along its top and its ends a wall is more uneven than on its sides.
instance uniform vec4 edge = vec4(0.0);

// How much more uneven that is.
const float UNEVEN = 2.1;

varying vec3 spot;
varying flat vec3 facet;
varying flat vec2 mine;
varying flat float pixels;
varying vec2 on_face;

void vertex() {
	facet = NORMAL;
	mine = COLOR.rg;
	on_face = UV;
	pixels = grid(length(MODEL_MATRIX[1].xyz) / room.y);
	if (bulge > 0.0) {
		vec3 at = VERTEX * room + place;
		// Which of its sides the corner is on. It moves straight out of those, and by where
		// it is in the wall, so that two pieces that meet in it move it alike.
		vec3 side = step(0.49, abs(VERTEX)) * sign(VERTEX);
		float lump = noise3(at * 1.3 + 5.0) * 0.65 + noise3(at * 2.9) * 0.35 - 0.4;
		float ragged = noise3(at * 1.7 + 23.0) * 0.55 + noise3(at * 3.9 + 7.0) * 0.45 - 0.42;
		vec3 out_by = vec3(0.0, 0.0, side.z * lump);
		out_by.y = side.y > 0.0 ? edge.w * ragged * UNEVEN : 0.0;
		out_by.x = side.x * (side.x < 0.0 ? edge.x : edge.y) * (noise3(at * 1.9 + 41.0) - 0.4) * UNEVEN;
		if (made_of == 3) {
			// Mud slumps, and is widest where it lies on the ground.
			out_by.xz += side.xz * vec2(side.x < 0.0 ? edge.x : edge.y, 1.0) * edge.z * (0.5 - VERTEX.y) * vec2(3.0, 1.6);
		}
		VERTEX += out_by * bulge / room;
	}
	spot = VERTEX * room + place;
}

void fragment() {
	vec3 at = (floor(spot * pixels) + 0.5) / pixels;
	float time = stepped(TIME, 12.0);
	vec3 out_to = normalize(NORMAL);
	if (made_of >= 2) {
		out_to = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		out_to *= sign(dot(out_to, VIEW));
	}
	bool joint = mine.y > 0.5;
	bool on_top = facet.y > 0.5;
	bool cold = water > 0.0 && wind > 0.0 && fire <= 0.0;
	bool hot = fire > 0.0 && water <= 0.0;
	float tint = hash3(vec3(floor(mine.x * 97.0), floor(place.xy / room.xy + 0.5)) + 0.5);
	float patchy = noise3(at * 1.4 + 9.0) * 0.7 + noise3(at * 3.1 + 2.0) * 0.3;
	float grain = hash3(floor(spot * pixels) + 0.5);
	float vein = min(abs(noise3(at * 1.5) - 0.5), abs(noise3(at * 1.7 + 17.0) - 0.5));
	vec3 color = vec3(0.0);
	vec3 shine = vec3(0.0);
	if (made_of == 0) {
		color = tint < 0.33 ? vec3(0.59, 0.55, 0.50) : (tint < 0.66 ? vec3(0.52, 0.48, 0.45) : vec3(0.66, 0.62, 0.55));
		if (hot) {
			color = tint < 0.33 ? vec3(0.29, 0.25, 0.26) : (tint < 0.66 ? vec3(0.36, 0.31, 0.30) : vec3(0.24, 0.22, 0.24));
		} else if (tint > 0.82 || patchy > 0.62) {
			color = mix(color, vec3(0.64, 0.48, 0.31), 0.6);
		}
		// Every stone is light along its upper edge and dark along its lower one.
		float up = on_top ? 0.5 : on_face.y;
		color *= up > 0.84 ? 1.14 : (up < 0.14 ? 0.78 : 1.0);
		color *= grain > 0.78 ? 1.1 : (grain < 0.2 ? 0.9 : 1.0);
		if (joint) {
			color = vec3(0.17, 0.14, 0.13);
		}
		if (nature > 0.0 && !hot && (joint || on_top || patchy < 0.37 || (up > 0.8 && grain > 0.4))) {
			// Moss, in the joints first.
			color = grain > 0.62 ? vec3(0.60, 0.77, 0.36) : (grain > 0.3 ? vec3(0.46, 0.67, 0.29) : vec3(0.36, 0.56, 0.24));
			color *= joint ? 0.62 : 1.0;
		}
		if (water > 0.0 && !cold) {
			color *= 0.82;
			if (joint) {
				float run = noise(vec2(at.x * 5.0 + at.z * 3.0, at.y * 3.0 + time * 2.0));
				color = run > 0.62 ? vec3(0.86, 0.95, 1.0) : (run > 0.38 ? vec3(0.45, 0.72, 0.89) : vec3(0.26, 0.50, 0.74));
			} else if (grain > 0.94) {
				color = vec3(0.80, 0.90, 0.96);
			}
		}
		if (cold && (on_top || up > 0.74 - 0.4 * patchy)) {
			color = grain > 0.4 ? vec3(0.96, 0.98, 1.0) : vec3(0.84, 0.91, 0.97);
		}
		if (hot) {
			float beat = 0.85 + 0.15 * sin(time * 3.0 + tint * 20.0);
			if (joint) {
				shine = (grain > 0.45 ? vec3(1.0, 0.86, 0.45) : vec3(1.0, 0.48, 0.14)) * beat;
				color = vec3(0.0);
			} else if (vein < 0.016) {
				shine = vec3(1.0, 0.48, 0.14) * beat;
				color = vec3(0.0);
			} else if (up < 0.14 || vein < 0.035) {
				color = vec3(0.42, 0.18, 0.12);
			}
		} else if (bright > 0.0 && nature + water <= 0.0) {
			shine = joint || vein < 0.035 ? vec3(1.0, 0.90, 0.55) : color * 0.25;
		}
	} else if (made_of == 1) {
		bool rim = min(on_face.x, 1.0 - on_face.x) < 0.1;
		color = tint > 0.72 ? vec3(0.80, 0.93, 1.0) : (tint > 0.3 ? vec3(0.57, 0.80, 0.94) : vec3(0.42, 0.67, 0.87));
		if (joint) {
			color = patchy > 0.55 ? vec3(0.62, 0.83, 0.95) : vec3(0.45, 0.69, 0.88);
			rim = vein < 0.022;
		}
		if (nature > 0.0 && patchy < 0.4) {
			// Green that is frozen in.
			color = mix(color, grain > 0.5 ? vec3(0.46, 0.67, 0.29) : vec3(0.36, 0.56, 0.24), 0.55);
		}
		color = rim ? vec3(0.96, 1.0, 1.0) : color;
		shine = color * 0.2;
	} else if (made_of == 2) {
		float leaf = noise3(at * 5.5) * 0.7 + patchy * 0.3;
		color = leaf > 0.62 ? vec3(0.62, 0.80, 0.36) : (leaf > 0.45 ? vec3(0.44, 0.65, 0.28) : (leaf > 0.3 ? vec3(0.33, 0.52, 0.22) : vec3(0.21, 0.36, 0.16)));
		if (hot) {
			color = mix(vec3(dot(color, vec3(0.33))), color, 0.35) * 0.62;
			if (vein < 0.02) {
				shine = vein < 0.007 ? vec3(1.0, 0.84, 0.42) : vec3(0.97, 0.42, 0.12);
			}
		}
		if (water > 0.0 && !cold) {
			// Drops run down it.
			float column = floor(at.x * pixels * 0.5 + at.z * 7.0);
			float fall = fract(hash(vec2(column, 3.0)) + time * 0.6 + at.y * 0.35);
			if (hash(vec2(column, 8.0)) > 0.72 && fall < 0.14) {
				color = fall < 0.04 ? vec3(0.94, 0.98, 1.0) : vec3(0.55, 0.80, 0.93);
			}
		}
		if (cold && (on_top || leaf > 0.55)) {
			color = grain > 0.4 ? vec3(0.96, 0.98, 1.0) : vec3(0.80, 0.90, 0.97);
		}
	} else {
		// It sags, very slowly.
		float wet = noise3(at * vec3(2.2, 1.0, 2.2) + vec3(0.0, time * 0.22, 0.0));
		color = wet > 0.62 ? vec3(0.54, 0.41, 0.28) : (wet > 0.4 ? vec3(0.45, 0.33, 0.22) : vec3(0.36, 0.26, 0.18));
		if (grain > 0.95) {
			color = vec3(0.74, 0.64, 0.49);
		}
		if (nature > 0.0 && (on_top || patchy < 0.36)) {
			color = grain > 0.5 ? vec3(0.46, 0.67, 0.29) : vec3(0.36, 0.56, 0.24);
		}
	}
	if (bright > 0.0) {
		shine += color * 0.3 * vec3(1.15, 1.05, 0.8);
	}
	if (dark > 0.0) {
		// Night lies on it in patches.
		float into = (patchy - 0.5) * 1.7 - (bright > 0.0 ? 0.02 : 0.24 - 0.55 * min(0.5, dark));
		if (into > 0.0) {
			bool deep = into > 0.3;
			color = color * (deep ? vec3(0.17, 0.12, 0.33) : vec3(0.40, 0.30, 0.66)) + (deep ? vec3(0.05, 0.028, 0.12) : vec3(0.02, 0.01, 0.05));
			shine *= deep ? vec3(0.45, 0.3, 0.6) : vec3(0.7, 0.55, 0.8);
			shine += color * 0.45;
			if (grain > 0.985) {
				shine = vec3(0.86, 0.80, 1.0);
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
