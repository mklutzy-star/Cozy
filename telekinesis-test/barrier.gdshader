// A force field wall or bubble. Like the telekinesis field it has no color, it only bends what is behind it:
// a little everywhere, more at its edges, and in rings running out from where a shot hits.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;

#include "bend.gdshaderinc"

uniform float strength : hint_range(0.0, 1.0) = 0.0; // fades in and out, set by barrier.gd
uniform vec2 wall_size = vec2(0.0); // metres, zero for a bubble
uniform vec4 hits[4]; // where shots hit, and how many seconds ago
uniform float shimmer = 0.02; // metres
uniform float ripple = 0.1; // metres

varying vec3 here;

void vertex() {
	here = VERTEX;
}

void fragment() {
	float edge;
	if (wall_size.x > 0.0) {
		edge = 1.0 - smoothstep(0.0, 0.35, min(min(UV.x, wall_size.x - UV.x), wall_size.y - UV.y));
	} else {
		if (!FRONT_FACING) {
			discard;
		}
		edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	}

	vec2 push = vec2(sin(here.y * 7.0 + TIME * 2.1) + sin(here.y * 3.0 + here.x * 4.0 - TIME * 1.3),
			sin((here.x + here.z) * 5.0 - TIME * 1.7) + sin(here.x * 3.0 - here.z * 4.0 + TIME * 1.1));
	push *= shimmer * (0.4 + 3.0 * edge);

	float light = 0.0;
	for (int i = 0; i < 4; i++) {
		vec3 away = here - hits[i].xyz;
		float ahead = length(away) - hits[i].w * 3.0; // how far in front of the running ring
		float ring = sin(ahead * 16.0) * exp(-ahead * ahead * 8.0) * exp(-hits[i].w * 2.5);
		push += normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(away, 0.0)).xy + 0.0001) * ring * ripple;
		light += abs(ring) * 0.15;
	}

	// From metres to part of the screen.
	vec2 scale = vec2(PROJECTION_MATRIX[0][0], -PROJECTION_MATRIX[1][1]) * 0.5 / max(-VERTEX.z, 0.1);
	ALBEDO = bent(SCREEN_UV, push * scale * strength, -VERTEX.z, INV_PROJECTION_MATRIX) + light * strength;
}
