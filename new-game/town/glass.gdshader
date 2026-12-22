shader_type spatial;
render_mode cull_disabled;
// Window glass. The picture's alpha says how much each pane hides. From far
// off, where the rooms behind are not drawn, the glass turns solid.

#include "res://town/turning.gdshaderinc"

uniform float clear_until = 26.0;
uniform float solid_from = 38.0;
// How brightly the panes shine to someone indoors. Turn it down at night.
uniform float daylight = 0.7;

void vertex() {
	int which = int(UV2.x + 0.5) - 1;
	if (which >= 0) {
		vec4 hinge = hinges[which];
		VERTEX = turned(VERTEX, hinge.xy, hinge.zw);
		NORMAL = turned(NORMAL, vec2(0.0), hinge.zw);
	}
}

void fragment() {
	vec4 pane = texture(picture, UV);
	ALBEDO = pane.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	ALPHA = mix(pane.a, 1.0, smoothstep(clear_until, solid_from, length(VERTEX)));
	if (!FRONT_FACING && pane.a < 0.95) {
		EMISSION = pane.rgb * daylight;
	}
}
