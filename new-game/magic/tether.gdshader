shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/plants.gdshaderinc"
// A vine that hangs between two places like a string. Tether works out where a few points of
// it are, and this draws a smooth line through them, with leaves on it.
// UV.y is how far along the tube a corner is. UV2.x is 1 for a leaf, and UV2.y says where on
// the vine that sits.

uniform vec3 points[14];
// How much of it is there, from the hand on.
uniform float grown = 1.0;
uniform float wither = 0.0;

varying flat float is_leaf;
varying float along;

vec3 place(float share) {
	float far = clamp(share, 0.0, 1.0) * 13.0;
	int n = int(min(floor(far), 12.0));
	float s = far - float(n);
	vec3 a = points[max(n - 1, 0)];
	vec3 b = points[n];
	vec3 c = points[n + 1];
	vec3 d = points[min(n + 2, 13)];
	return 0.5 * (2.0 * b + (c - a) * s + (2.0 * a - 5.0 * b + 4.0 * c - d) * s * s + (3.0 * b - a - 3.0 * c + d) * s * s * s);
}

void vertex() {
	is_leaf = UV2.x;
	float share = (is_leaf > 0.5 ? UV2.y : UV.y) * grown;
	vec3 at = place(share);
	vec3 on = normalize(place(share + 0.02) - place(share - 0.02) + vec3(0.0, 0.0001, 0.0));
	vec3 side = normalize(cross(on, vec3(0.31, 0.2, 0.93)));
	vec3 front = cross(on, side);
	along = share * 9.0;
	if (is_leaf > 0.5) {
		// Now on one side of it and now on the other, and each hangs a little.
		float turn = UV2.y * 47.0;
		vec3 out_of = side * cos(turn) + front * sin(turn);
		vec3 across = normalize(cross(out_of, on));
		float sway = sin(TIME * 2.1 + UV2.y * 30.0) * 0.12;
		vec3 tip = normalize(out_of + vec3(0.0, 0.35 - sway - wither, 0.0));
		float big = 0.19 * smoothstep(0.0, 0.12, grown - UV2.y) * (1.0 - 0.4 * wither);
		VERTEX = at + (tip * (1.0 - UV.y) + across * (UV.x - 0.5)) * big;
		NORMAL = vec3(0.0, 1.0, 0.0);
	} else {
		// It is thinner towards the end, and round.
		float thick = mix(1.15, 0.8, share) * (1.0 - 0.35 * wither);
		NORMAL = side * NORMAL.x + front * NORMAL.z;
		VERTEX = at + NORMAL * 0.017 * thick;
	}
}

void fragment() {
	vec4 leaf = plant(is_leaf > 0.5 ? 9.0 : 16.0, is_leaf > 0.5 ? UV : fract(vec2(UV.x * 2.0, along)));
	if (is_leaf > 0.5 && leaf.a < 0.5) {
		discard;
	}
	float light = dot(leaf.rgb, vec3(0.35, 0.5, 0.15));
	ALBEDO = for_screen(mix(leaf.rgb, vec3(0.80, 0.60, 0.34) * (light + 0.12), wither)) * 0.7;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.45, 1.0, smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION) / PI;
}
