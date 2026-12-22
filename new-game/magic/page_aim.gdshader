shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, blend_mix;
#include "res://magic/fx.gdshaderinc"
// The pale outline of a ball that isn't there yet: bright at its edge, and nearly
// nothing in the middle.

uniform vec4 color : source_color = vec4(1.0);

void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = mix(color.rgb, vec3(1.0), 0.45);
	ALPHA = 0.07 + 0.7 * smoothstep(0.5, 0.92, edge);
}
