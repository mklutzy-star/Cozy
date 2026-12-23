shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/plants.gdshaderinc"
// A curtain of leaves in a doorway, and the plants round it. The curtain hangs from the
// lintel in rows, like the tiles of a roof. It is drawn aside from the middle, each leaf
// turning edge on, and the lower ones follow the upper ones.
// INSTANCE_CUSTOM: which plant it is, how far down it hangs (0 at the lintel, 1 at the
// threshold), whether it is part of the curtain, and a number of its own.

// Where the middle of the threshold is, which way runs across it, and half how wide it is.
uniform vec3 foot = vec3(0.0);
uniform vec3 across = vec3(1.0, 0.0, 0.0);
uniform float half_wide = 0.6;
// From 0 to about 2: it grows from the top down.
uniform float grown = 0.0;
// 0 is shut, 1 is drawn aside.
uniform float open = 0.0;
// How hard it swings after it has been moved, and which way whoever moved it went.
uniform vec3 swing = vec3(0.0);
uniform float wither = 0.0;

varying flat float which;
varying flat float own;
varying flat float down;
varying flat float is_curtain;

void vertex() {
	which = INSTANCE_CUSTOM.x;
	down = INSTANCE_CUSTOM.y;
	is_curtain = INSTANCE_CUSTOM.z;
	own = INSTANCE_CUSTOM.w;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 off = VERTEX - root;
	// It springs out, a little too far at first.
	float since = max((grown - down) * 4.0, 0.0);
	off *= max(1.0 - exp(-since * 3.0) * cos(since * 4.5), 0.0) * (1.0 - 0.45 * wither);
	float far = 1.0 - UV.y;
	if (is_curtain > 0.5) {
		vec3 out_of = cross(across, vec3(0.0, 1.0, 0.0));
		float x = dot(root - foot, across);
		float side = x < 0.0 ? -1.0 : 1.0;
		float aside = smoothstep(0.0, 1.0, clamp(open * 1.45 - down * 0.45, 0.0, 1.0));
		// They crowd together at the post, the outermost first.
		float to = side * (half_wide + 0.05 - 0.13 * (1.0 - abs(x) / half_wide) - 0.05 * fract(own * 7.0));
		root += across * (mix(x, to, aside) - x);
		// Every other one turns the other way, as the folds of a curtain do.
		float turn = aside * (fract(own * 13.0) < 0.5 ? -1.25 : 1.25);
		vec2 flat_off = vec2(dot(off, across), dot(off, out_of));
		flat_off = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * flat_off;
		off = across * flat_off.x + out_of * flat_off.y + vec3(0.0, off.y, 0.0);
		root += swing * (0.25 + down) * (0.7 + 0.3 * sin(own * 20.0));
		off += swing * far * 0.6;
	}
	float sway = sin(TIME * 1.7 + root.x * 0.9 + root.z * 0.7 + root.y * 1.3) + 0.5 * sin(TIME * 3.1 + own * 6.0);
	off += (across * 0.6 + cross(across, vec3(0.0, 1.0, 0.0))) * sway * 0.022 * far;
	off.y -= wither * far * 0.12;
	VERTEX = root + off;
}

void fragment() {
	vec4 leaf = plant(which, UV);
	if (leaf.a < 0.5) {
		discard;
	}
	// Each a little different, and dark where the row above hangs over it.
	vec3 color = leaf.rgb;
	if (is_curtain > 0.5) {
		color *= mix(vec3(0.72, 0.86, 0.70), vec3(1.16, 1.10, 0.86), fract(own * 5.3));
		color *= mix(0.62, 1.0, smoothstep(0.05, 0.55, 1.0 - UV.y));
	}
	float light = dot(color, vec3(0.35, 0.5, 0.15));
	color = mix(color, vec3(0.80, 0.58, 0.30) * (light * 0.9 + 0.12), clamp(wither * 1.6 - own * 0.6, 0.0, 1.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = for_screen(color) * 0.7;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.5, 1.0, smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION) / PI;
}
