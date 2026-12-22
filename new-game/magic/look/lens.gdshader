shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// A drop as clear as glass, with the sun in it: what is behind it looks twice as big, and
// everything round that is squeezed into its rim.

uniform sampler2D behind : hint_screen_texture, repeat_disable, filter_nearest;
uniform float bigger = 2.0;

varying flat vec2 centre;

void vertex() {
	vec4 mid = PROJECTION_MATRIX * vec4(MODELVIEW_MATRIX[3].xyz, 1.0);
	centre = mid.xy / mid.w * 0.5 + 0.5;
}

void fragment() {
	float time = stepped(TIME, 10.0);
	vec3 out_to = normalize(NORMAL);
	float rim = 1.0 - clamp(dot(out_to, normalize(VIEW)), 0.0, 1.0);
	// Inside it is a plain magnifying glass. Towards the rim it takes in more and more.
	float by = mix(1.0 / bigger, 1.9, smoothstep(0.32, 0.95, rim));
	vec2 seen = centre + (SCREEN_UV - centre) * by;
	vec3 color = texture(behind, clamp(seen, 0.002, 0.998)).rgb;
	vec2 cell = floor(UV * vec2(56.0, 36.0));
	// Bent light gathers in a bright band inside the rim, and wanders a little.
	float band = smoothstep(0.42, 0.52, rim) * (1.0 - smoothstep(0.60, 0.72, rim));
	band *= 0.55 + 0.45 * sin(atan(out_to.y, out_to.x) * 3.0 + time * 1.3);
	color = mix(color * vec3(0.97, 1.0, 1.02), for_screen(vec3(1.0, 0.95, 0.74)), 0.45 * band);
	if (rim > 0.80) {
		color = mix(color, for_screen(hash(cell) > 0.5 ? vec3(0.62, 0.86, 0.98) : vec3(0.40, 0.68, 0.90)), rim > 0.9 ? 0.85 : 0.55);
	}
	// A window of light on its shoulder.
	vec2 shine = out_to.xy - vec2(-0.42, 0.48);
	if (abs(shine.x) < 0.10 && abs(shine.y) < 0.13 || length(out_to.xy - vec2(0.45, -0.50)) < 0.06) {
		color = for_screen(vec3(1.0, 1.0, 0.98));
	}
	ALBEDO = color;
}
