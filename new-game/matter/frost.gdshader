shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// Frost that creeps over the ground in ferns, out from the middle.

uniform float seed = 0.0;
uniform float grown = 1.0;
uniform float fade = 1.0;

void fragment() {
	vec2 at = chunky(UV, vec2(56.0)) - 0.5;
	float out_by = length(at) * 2.0;
	float turn = atan(at.y, at.x);
	// Six main stems with feathers off them.
	float arm = abs(fract(turn / TAU * 7.0 + seed + noise(at * 4.0 + seed) * 0.35) - 0.5) * 2.0;
	float feather = abs(fract(out_by * 5.0 - arm * 1.7 + noise(at * 9.0 + seed) * 1.1) - 0.5) * 2.0;
	float fern = max(1.0 - arm * (2.0 + out_by * 7.0), (1.0 - feather * 2.6) * (1.0 - out_by * 0.3) * step(noise(at * 7.0 - seed), 0.6));
	float rough = noise(at * 14.0 + seed * 9.0);
	float inside = grown * 1.05 - out_by - (rough - 0.5) * 0.5;
	if (inside < 0.0) {
		discard;
	}
	bool line = fern > 0.35;
	if (!shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, (line ? 0.95 : 0.35 + 0.4 * rough) * fade * smoothstep(0.0, 0.16, inside))) {
		discard;
	}
	ALBEDO = for_screen(line ? vec3(0.97, 0.995, 1.0) : vec3(0.74, 0.87, 0.95));
}
