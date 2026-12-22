shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/plants.gdshaderinc"
// A butterfly: two wings hinged along its body, which lies along Z. UV2.x is the
// side a wing is on.

uniform float wing = 18.0;
// How fast it beats its wings. At 0 it rests, and opens and shuts them slowly.
uniform float beat = 1.0;
uniform float phase = 0.0;

void vertex() {
	float side = UV2.x;
	float flap = sin(phase) * mix(0.55, 1.05, beat) + mix(0.75, 0.25, beat);
	float out_to = abs(VERTEX.x);
	VERTEX = vec3(side * out_to * cos(flap), out_to * sin(flap), VERTEX.z);
}

void fragment() {
	vec4 color = plant(wing, UV);
	// One that flies right past the camera thins out.
	if (color.a < 0.5 || !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, (-VERTEX.z - 0.7) * 2.0)) {
		discard;
	}
	ALBEDO = for_screen(color.rgb) * 0.9;
}
