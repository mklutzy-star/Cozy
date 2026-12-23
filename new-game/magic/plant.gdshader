shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/plants.gdshaderinc"
// Plants that Quicken wakes, each a small painted card. They spring up one after
// another, sway, bend away from the detective's coat and from wind, and wither.
// INSTANCE_CUSTOM: which plant it is, when it comes up, how far it leans over
// (0 stands, 1 lies flat), and a number of its own.

uniform float now = 0.0;
uniform float size = 1.0;
uniform vec3 feet = vec3(0.0, -1000.0, 0.0);
// A push from wind: which way and how hard.
uniform vec3 gust = vec3(0.0);
uniform float wither = 0.0;
uniform float burnt = 0.0;
// How much of the frost on them is left. One plant thaws before another, and
// each from its foot up.
uniform float frost = 0.0;
// Flowers of the night shine by themselves, in this tone.
uniform float glow = 0.0;
uniform vec3 glow_tone = vec3(0.70, 0.78, 1.0);

varying flat float which;
varying flat float flat_down;
varying flat float own;

void vertex() {
	which = INSTANCE_CUSTOM.x;
	flat_down = INSTANCE_CUSTOM.z;
	own = INSTANCE_CUSTOM.w;
	vec3 root = MODEL_MATRIX[3].xyz;
	float seed = INSTANCE_CUSTOM.w;
	float since = now - INSTANCE_CUSTOM.y;
	// First a thin shoot, then it unfolds.
	float up = since <= 0.0 ? 0.0 : 1.0 - exp(-since * 5.0) * cos(since * 7.0);
	float open = since <= 0.12 ? 0.12 : 1.0 - 0.88 * exp(-(since - 0.12) * 4.2) * cos((since - 0.12) * 8.5);
	float full = size * (1.0 - 0.35 * wither) * (1.0 - 0.8 * burnt);
	float tall = length(MODEL_MATRIX[1].xyz) * up * full;
	float high = (1.0 - UV.y) * (1.0 - INSTANCE_CUSTOM.z);
	vec3 stem = normalize(MODEL_MATRIX[1].xyz);
	vec3 off_root = VERTEX - root;
	vec3 along = stem * dot(off_root, stem);
	VERTEX = root + (along * up + (off_root - along) * open * min(up, 1.0)) * full;
	float sway = sin(TIME * 1.7 + root.x * 0.6 + root.z * 0.4) + 0.5 * sin(TIME * 3.3 + seed * 6.0);
	vec2 bend = vec2(0.07, 0.03) * sway;
	vec2 off = root.xz - feet.xz;
	float near = abs(root.y - feet.y) < 1.0 ? 1.0 - smoothstep(0.2, 0.75, length(off)) : 0.0;
	bend += normalize(off + vec2(0.001)) * near * 0.75;
	bend += gust.xz * (0.6 + 0.4 * sin(TIME * 23.0 + seed * 9.0));
	bend += vec2(cos(seed * 40.0), sin(seed * 40.0)) * wither * 0.5;
	bend *= high * high * tall;
	VERTEX.xz += bend;
	VERTEX.y -= length(bend) * 0.45;
	// Things that float ride the water a little.
	VERTEX.y += INSTANCE_CUSTOM.z * sin(TIME * 1.4 + seed * 7.0) * 0.012;
}

void fragment() {
	vec4 leaf = plant(which, UV);
	if (leaf.a < 0.5) {
		discard;
	}
	// Darker at the foot, where the others shade it.
	vec3 color = leaf.rgb * mix(0.58, 1.0, max(smoothstep(0.0, 0.5, 1.0 - UV.y), flat_down));
	float light = dot(color, vec3(0.35, 0.5, 0.15));
	color = mix(color, vec3(0.86, 0.68, 0.40) * (light * 0.9 + 0.12), wither);
	if (frost > 0.0 && UV.y < frost * 2.6 - fract(own * 7.3) * 1.3) {
		color = vec3(0.82, 0.93, 1.0) * (light * 0.55 + 0.5);
	}
	color = mix(color, vec3(0.09, 0.08, 0.08), burnt);
	// Lit like the grass, whichever way the card faces.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = for_screen(color) * 0.7;
	// Petals are what is not green.
	float petal = smoothstep(0.02, 0.2, max(leaf.r, leaf.b) - leaf.g);
	EMISSION = for_screen(mix(leaf.rgb, glow_tone, 0.3) * mix(0.16, 1.0, petal) * glow * (1.0 - max(wither, burnt)));
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.5, 1.0, smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION) / PI;
}
