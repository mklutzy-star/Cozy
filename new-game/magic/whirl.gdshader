shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// One skin of a whirlwind: torn bands that wind up round a swaying middle. Its
// mesh is a tube that says only where on it each point is: UV.x is how far
// round and UV.y how far up.

uniform float tall = 2.5;
uniform float wide = 1.0;
uniform float spin = 1.5;
uniform float seed = 0.0;
// How torn it is. Higher is thinner.
uniform float torn = 0.5;
// Its big pixels: how many go round it, and how many up it.
uniform vec2 cells = vec2(52.0, 34.0);
uniform vec2 lean = vec2(0.0);
uniform vec4 pale = vec4(1.0);
uniform vec4 tone = vec4(1.0);
uniform vec4 dark = vec4(1.0);

void vertex() {
	float angle = UV.x * TAU;
	float out_to = whirl_wide(UV.y) * wide * (1.0 + 0.07 * sin(UV.y * 17.0 - TIME * 9.0 + seed));
	vec2 middle = whirl_sway(UV.y, TIME, lean);
	VERTEX = vec3(cos(angle) * out_to + middle.x, UV.y * tall, sin(angle) * out_to + middle.y);
}

void fragment() {
	vec2 at = vec2(floor(UV.x * cells.x) / cells.x, (floor(UV.y * cells.y) + 0.5) / cells.y);
	float turn = at.x + seed - stepped(TIME, 18.0) * spin;
	float bands = coil(vec2(turn * 5.0, at.y * 11.0 - turn * 3.0), 5.0, 3.0);
	float threads = coil(vec2(turn * 11.0, at.y * 27.0 - turn * 6.0), 11.0, 6.0);
	float body = bands * 0.62 + threads * 0.38;
	// It frays at the top.
	body -= torn * 0.5 + smoothstep(0.62, 1.0, at.y) * 0.24 - (1.0 - smoothstep(0.0, 0.2, at.y)) * 0.12;
	if (body < 0.16 || !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, (body - 0.14) * 7.0)) {
		discard;
	}
	ALBEDO = for_screen(body > 0.36 ? pale.rgb : (body > 0.25 ? tone.rgb : dark.rgb));
}
