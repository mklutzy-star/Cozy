shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;
#include "res://magic/fx.gdshaderinc"
// A sign that somebody drew in ink that can't be seen. In the light of a spell it shows,
// bright where the pen has gone last. The mesh is pen strokes, about a metre wide in here.

uniform vec3 color : source_color = vec3(1.0, 0.8, 0.4);
uniform vec3 pale : source_color = vec3(1.0, 0.95, 0.75);
// How much of it can be seen, from 0 to 1.
uniform float shown = 1.0;

varying vec2 at;

void vertex() {
	at = VERTEX.xy;
}

void fragment() {
	float time = stepped(TIME, 12.0);
	float grain = noise(at * 24.0);
	float run = smoothstep(0.75, 1.0, sin(atan(at.y, at.x) + time * 1.6) * 0.5 + 0.5);
	if (!shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, shown * (0.75 + 0.5 * grain))) {
		discard;
	}
	ALBEDO = for_screen(mix(color, pale, max(run, step(0.72, grain))));
}
