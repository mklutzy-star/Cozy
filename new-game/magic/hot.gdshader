shader_type spatial;
render_mode blend_add, unshaded, cull_back, shadows_disabled, depth_draw_never;
#include "res://magic/fx.gdshaderinc"
// The glow of something hot, over whatever it looks like. It is in patches, goes from yellow
// to a dull red, and leaves the edges first. `hot` goes from 1 down to 0.

uniform float hot = 1.0;
uniform float seed = 0.0;
// The hottest place, and how far from there it is cold.
uniform vec3 middle = vec3(0.0);
uniform float reach = 1.0;

varying vec3 at;
varying vec3 out_of;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_of = abs(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz));
	VERTEX += NORMAL * 0.004;
}

void fragment() {
	// The side of it that is looked at, in pixels of 4 cm.
	vec2 flat_at = out_of.y > 0.6 ? at.xz : (out_of.x > out_of.z ? at.zy : at.xy);
	flat_at = chunky(flat_at, vec2(25.0));
	float lumps = noise(flat_at * 2.6 + seed) * 0.6 + noise(flat_at * 7.0 + seed) * 0.4;
	float beat = 0.04 * sin(stepped(TIME, 8.0) * 2.4 + lumps * 9.0);
	float heat = hot * 1.2 - 0.75 * lumps - 0.35 * smoothstep(0.35, 1.0, distance(at, middle) / reach) + beat;
	vec3 color = heat > 0.92 ? vec3(0.72, 0.40, 0.12) : (heat > 0.68 ? vec3(0.62, 0.21, 0.04) : (heat > 0.44 ? vec3(0.43, 0.08, 0.03) : (heat > 0.2 ? vec3(0.24, 0.04, 0.02) : vec3(0.0))));
	ALBEDO = for_screen(color) * step(0.001, hot);
}
