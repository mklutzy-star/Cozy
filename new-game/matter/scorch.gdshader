shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://flecks/fx.gdshaderinc"
// Burnt ground: black in the middle, brown at a ragged edge, with embers in it
// while the fire is young.

uniform float seed = 0.0;
// How far it has spread, 0 to 1.
uniform float grown = 1.0;
uniform float embers = 0.0;

void fragment() {
	vec2 at = chunky(UV, vec2(30.0)) - 0.5;
	float inside = grown - length(at) * 2.0 - (noise(at * 10.0 + seed) - 0.35) * 0.5;
	if (inside < 0.0 || !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, 0.35 + inside * 2.6)) {
		discard;
	}
	vec3 color = inside > 0.2 ? vec3(0.10, 0.085, 0.085) : vec3(0.23, 0.175, 0.135);
	float hot = noise(at * 24.0 + seed + vec2(0.0, stepped(TIME, 5.0) * 0.5));
	if (inside > 0.1 && hot > 1.05 - 0.45 * embers) {
		color = hot > 1.17 - 0.45 * embers ? vec3(1.0, 0.68, 0.24) : vec3(0.86, 0.27, 0.08);
	}
	ALBEDO = for_screen(color);
}
