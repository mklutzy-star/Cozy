shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// Spikes of ice. Each sinks into the frost it stands on as that melts.
// COLOR.rgb is the way it points, COLOR.a how far up it a corner is, UV the spot
// of the frost it stands on, and UV2.x its height.

uniform sampler2D thick : filter_linear, repeat_disable;
uniform float worn = 0.0;

varying float up_it;

void vertex() {
	up_it = COLOR.a;
	float left = clamp((textureLod(thick, UV, 0.0).r - worn) * 2.6, 0.0, 1.0);
	vec3 way = COLOR.rgb * 2.0 - 1.0;
	VERTEX -= way * UV2.x * (up_it * (1.0 - left) + 0.12 * (1.0 - left));
}

void fragment() {
	ALBEDO = for_screen(up_it > 0.84 ? vec3(1.0) : (up_it > 0.4 ? vec3(0.76, 0.89, 0.95) : vec3(0.50, 0.71, 0.82)));
}
