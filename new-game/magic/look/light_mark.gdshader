shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;
#include "res://magic/fx.gdshaderinc"
// The sign over a thing that an arrow of light has marked. It faces whoever looks, never
// gets smaller than a fingernail on the screen, and shows through walls, only thinner.

uniform vec3 color : source_color = vec3(1.0, 0.8, 0.4);
uniform vec3 pale : source_color = vec3(1.0, 0.95, 0.75);
uniform float shown = 1.0;
uniform sampler2D depths : hint_depth_texture, filter_nearest;

// Metres from which it stops getting smaller.
const float NEAR = 6.0;

varying vec2 at;
varying float far;

void vertex() {
	at = VERTEX.xy;
	vec3 middle = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	far = -middle.z;
	middle.xy += VERTEX.xy * max(far / NEAR, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(middle, 1.0);
}

void fragment() {
	float time = stepped(TIME, 12.0);
	vec4 there = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, texture(depths, SCREEN_UV).r) * 2.0 - 1.0, 1.0);
	float hidden = step(-there.z / there.w + 0.3, far);
	float run = smoothstep(0.6, 1.0, sin(atan(at.y, at.x) + time * 1.6) * 0.5 + 0.5);
	if (!shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, shown * mix(1.0, 0.5, hidden))) {
		discard;
	}
	ALBEDO = for_screen(mix(color, pale, run));
}
