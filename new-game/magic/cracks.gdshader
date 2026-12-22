shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://magic/fx.gdshaderinc"
// Light that spreads along the joints between the stones of a wall.

uniform vec4 color : source_color = vec4(1.0);
uniform vec4 pale : source_color = vec4(1.0);
// Stones across and up.
uniform vec2 stones = vec2(4.0, 6.0);
// The size of the sheet in metres.
uniform vec2 across = vec2(1.3, 2.15);
uniform float grown = 0.0;
uniform float fade = 1.0;

void fragment() {
	vec2 metres = (floor(UV * across * 44.0) + 0.5) / 44.0;
	vec2 at = metres / across;
	float row = floor((1.0 - at.y) * stones.y);
	vec2 stone = vec2(at.x * stones.x + (mod(row, 2.0) < 0.5 ? 0.0 : 0.5), (1.0 - at.y) * stones.y);
	vec2 edge = min(fract(stone), 1.0 - fract(stone)) * across / stones;
	float joint = min(edge.x, edge.y) + (noise(metres * 16.0) - 0.5) * 0.035;
	float from_middle = length((at - vec2(0.5, 0.45)) * across);
	float ahead = grown * 1.5 - from_middle - noise(metres * 5.0) * 0.25;
	if (joint > 0.026 || ahead < 0.0 || at.x < 0.0 || at.x > 1.0) {
		discard;
	}
	ALBEDO = joint < 0.012 || ahead < 0.12 ? mix(pale.rgb, vec3(1.0), 0.5) : color.rgb;
	ALPHA = fade * (joint < 0.012 ? 1.0 : 0.75);
}
