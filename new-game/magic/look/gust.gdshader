shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// Wind made visible: torn pale bands that run along a strip or a skin. UV.x runs along it
// and comes round again at 1, UV.y across it from edge to edge.

uniform vec3 pale = vec3(1.0, 1.0, 0.98);
uniform vec3 tone = vec3(0.86, 0.88, 0.82);
uniform vec3 dark = vec3(0.62, 0.67, 0.68);
uniform float speed = 1.1;
// Bands along it before they come round again, and across it.
uniform vec2 cells = vec2(7.0, 5.0);
uniform float torn = 0.5;
uniform vec2 pixels = vec2(64.0, 14.0);
// 1 for a strip with frayed edges, 0 for a skin that closes on itself.
uniform float fray = 1.0;

varying flat float seed;

void vertex() {
	seed = floor(INSTANCE_CUSTOM.x * 90.0);
}

void fragment() {
	vec2 at = chunky(UV, pixels);
	float run = at.x - stepped(TIME, 18.0) * speed;
	float bands = coil(vec2(run * cells.x, at.y * cells.y + seed), cells.x, 0.0);
	float threads = coil(vec2(run * cells.x * 2.0, at.y * cells.y * 2.6 + seed), cells.x * 2.0, 0.0);
	float body = bands * 0.6 + threads * 0.4 - torn * 0.5;
	body -= fray * pow(abs(at.y - 0.5) * 2.0, 2.0) * 0.32;
	if (body < 0.1 || !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, (body - 0.06) * 6.0)) {
		discard;
	}
	ALBEDO = for_screen(body > 0.32 ? pale : (body > 0.2 ? tone : dark));
}
