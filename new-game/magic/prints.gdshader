shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
#include "res://magic/fx.gdshaderinc"
// Footprints of light. INSTANCE_CUSTOM.x is each one's place in the walk, from
// 0 for the first to 1 for the last, and .y is 1 for a left foot.

// How much of the walk has appeared.
uniform float shown = 0.0;
uniform float fade = 1.0;

varying flat float order;
varying flat float left;

void vertex() {
	order = INSTANCE_CUSTOM.x;
	left = INSTANCE_CUSTOM.y;
}

void fragment() {
	vec2 at = chunky(UV, vec2(9.0, 18.0)) - 0.5;
	at.x *= left > 0.5 ? -1.0 : 1.0;
	// A sole, wider across the ball of the foot, and a heel behind a gap.
	float sole = length((at - vec2(0.03, -0.16)) / vec2(0.36, 0.33));
	float heel = length((at - vec2(-0.03, 0.34)) / vec2(0.27, 0.15));
	float shape = min(sole, heel);
	// A light runs along the walk, the way they went.
	float run = fract(order * 2.0 - stepped(TIME, 12.0) * 0.5);
	float bright = smoothstep(0.75, 1.0, run);
	if (shape > 1.0 || order > shown || !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, fade * (0.55 + 0.45 * bright))) {
		discard;
	}
	vec3 color = shape < 0.72 ? vec3(0.78, 0.87, 1.0) : vec3(0.55, 0.68, 0.94);
	ALBEDO = for_screen(mix(color, vec3(1.0), bright * 0.8));
}
