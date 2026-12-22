shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// Frost that creeps over the ground in ferns, out from the middle. It is gone
// wherever it has melted, and the ground there is dark with water for a while.

uniform float seed = 0.0;
uniform float grown = 1.0;
uniform float fade = 1.0;
// How thick it is, and how much has worn off everywhere since.
uniform sampler2D thick : filter_linear, repeat_disable;
uniform float worn = 0.0;

void fragment() {
	vec2 at = chunky(UV, vec2(56.0)) - 0.5;
	float out_by = length(at) * 2.0;
	float turn = atan(at.y, at.x);
	// Six main stems with feathers off them.
	float arm = abs(fract(turn / TAU * 7.0 + seed + noise(at * 4.0 + seed) * 0.35) - 0.5) * 2.0;
	float feather = abs(fract(out_by * 5.0 - arm * 1.7 + noise(at * 9.0 + seed) * 1.1) - 0.5) * 2.0;
	float fern = max(1.0 - arm * (2.0 + out_by * 7.0), (1.0 - feather * 2.6) * (1.0 - out_by * 0.3) * step(noise(at * 7.0 - seed), 0.6));
	float rough = noise(at * 14.0 + seed * 9.0);
	// The ferns are thicker than what lies between them, so they stay longer.
	float left = texture(thick, at + 0.5).r - worn + (rough - 0.5) * 0.3 + clamp(fern, 0.0, 1.0) * 0.12 - 0.13;
	float inside = min(grown * 1.05 - out_by - (rough - 0.5) * 0.5, left);
	if (inside < 0.0) {
		discard;
	}
	bool line = fern > 0.35;
	bool edge = left < 0.045;
	if (!shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, (line ? 0.95 : 0.35 + 0.4 * rough) * fade * smoothstep(0.0, 0.1, inside + 0.03))) {
		discard;
	}
	ALBEDO = for_screen(edge ? vec3(0.50, 0.68, 0.80) : (line ? vec3(0.97, 0.995, 1.0) : vec3(0.74, 0.87, 0.95)));
}
