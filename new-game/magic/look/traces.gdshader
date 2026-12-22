shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/look/sole.gdshaderinc"
// Old footprints in the light of a spell. They are pressed into the ground, so one side of
// each is bright and the other in the shade, whichever way the light comes from. A little
// light rises from each, so that they can be seen from far off as well.
// INSTANCE_CUSTOM.x is each one's place in the walk, .y is 1 for a left foot and .z how old
// it is, from 0 to 1. In the part of the mesh that stands up UV.x goes from 2 to 3.

// Where each light is and how far it reaches. For a beam `starts` is its other end, and its
// w is 1 for light with dark in it, and 2 for dust. In dust they are chalk marks that nothing
// rises from, and only the new ones show. With 3 the old ones show too.
uniform vec4 lamps[8];
uniform vec4 starts[8];
uniform int many = 0;

varying flat vec4 about;
varying flat float lit;
varying flat float pale;
varying flat float stands;
varying flat vec2 towards;

void vertex() {
	about = INSTANCE_CUSTOM;
	stands = step(1.5, UV.x);
	vec3 at = MODEL_MATRIX[3].xyz;
	lit = 0.0;
	pale = 0.0;
	towards = vec2(1.0, 0.0);
	for (int n = 0; n < many; n++) {
		vec3 along = starts[n].xyz - lamps[n].xyz;
		vec3 to = lamps[n].xyz + along * clamp(dot(at - lamps[n].xyz, along) / max(dot(along, along), 0.0001), 0.0, 1.0) - at;
		float share = 1.0 - length(to) / max(lamps[n].w, 0.01);
		if (share > lit) {
			lit = share;
			pale = starts[n].w;
			towards = normalize(vec2(dot(to, MODEL_MATRIX[0].xyz), dot(to, MODEL_MATRIX[2].xyz)) + vec2(0.0001));
		}
	}
	lit = smoothstep(0.0, 0.3, lit) * (1.0 - (pale > 1.5 ? 0.25 : 0.45) * about.z);
	if (pale > 1.5 && pale < 2.5) {
		lit *= 1.0 - smoothstep(0.35, 0.5, about.z);
	}
	if (stands > 0.5 && pale > 1.5) {
		lit = 0.0;
	}
	if (stands > 0.5) {
		MODELVIEW_MATRIX = upright(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX);
	}
}

void fragment() {
	// A light runs along the walk, the way they went.
	float time = stepped(TIME, 12.0);
	float run = smoothstep(0.7, 1.0, fract(about.x * 2.0 - time * 0.5));
	vec3 bright = mix(vec3(1.0, 0.93, 0.62), vec3(0.93, 0.97, 1.0), min(pale, 1.0));
	vec3 mid = mix(vec3(0.96, 0.68, 0.22), vec3(0.56, 0.70, 0.98), min(pale, 1.0));
	vec3 deep = mix(vec3(0.27, 0.14, 0.04), vec3(0.10, 0.14, 0.36), min(pale, 1.0));
	bool is_dust = pale > 1.5;
	vec3 color;
	float shown = lit;
	if (stands > 0.5) {
		// Motes that rise out of it and thin out.
		float across = UV.x - 2.0;
		float lane = floor(across * 9.0);
		vec2 cell = vec2(lane, floor((1.0 - UV.y) * 17.0 - time * (2.0 + 1.5 * hash(vec2(lane, about.x * 31.0)))));
		float high = 1.0 - UV.y;
		if (hash(cell + about.x * 57.0) < 0.66 + 0.32 * high + 0.12 * abs(across * 2.0 - 1.0) - 0.22 * run) {
			discard;
		}
		color = high < 0.35 ? bright : mid;
	} else {
		vec2 off;
		float shape = sole(UV, about.y, off);
		if (shape > 1.0) {
			discard;
		}
		// The wall on the far side faces the light.
		color = shape < 0.62 ? mix(deep, mid, run * 0.8) : (dot(normalize(off), towards) < 0.25 ? bright : mid);
		if (is_dust) {
			// Chalk sticks to the sole and leaves out its nails.
			color = shape > 0.78 ? vec3(0.24, 0.17, 0.10) : (nails(UV) > 0.5 ? vec3(0.42, 0.33, 0.22) : vec3(0.99, 0.95, 0.84));
		}
	}
	if (!shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, shown)) {
		discard;
	}
	ALBEDO = for_screen(color);
}
