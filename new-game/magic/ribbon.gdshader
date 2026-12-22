shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// A line of wind. Only the part between `tail` and `head` shows: solid at the
// head, and wearing away behind it.

uniform vec4 color : source_color = vec4(1.0);
uniform float head = 1.0;
uniform float tail = 0.0;
uniform float alpha = 1.0;

void fragment() {
	float along = (floor(UV.x * 90.0) / 90.0 - tail) / max(head - tail, 0.01);
	if (UV.x > head || UV.x < tail || !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, along * 1.6 * alpha)) {
		discard;
	}
	ALBEDO = color.rgb * (along > 0.7 ? 1.0 : (along > 0.35 ? 0.92 : 0.8));
}
