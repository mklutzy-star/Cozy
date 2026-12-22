shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/ward.gdshaderinc"
// The lines of a Threshold: a bright thread with light round it. UV.x says when
// each part is drawn, from 0 to 1, and UV.y how far it is from the middle.

uniform vec4 color : source_color = vec4(1.0);
uniform vec4 pale : source_color = vec4(1.0);
// The part between `tail` and `head` shows.
uniform float head = 0.0;
uniform float tail = 0.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	if (UV.x > head || UV.x < tail) {
		discard;
	}
	float ring = rings((floor(at * 36.0) + 0.5) / 36.0, 2.6, 1.2);
	float drawing = UV.x > head - 0.05 && head < 1.0 || UV.x < tail + 0.05 && tail > 0.0 ? 1.0 : 0.0;
	float off = abs(UV.y);
	bool thread = off < 0.2 + 0.25 * max(ring, drawing);
	if (!thread && !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, (1.0 - off) * (0.42 + ring + drawing * 0.6))) {
		discard;
	}
	// A spark keeps running along each line.
	float spark = fract(UV.x * 2.0 - stepped(TIME, 15.0) * 0.45);
	ALBEDO = for_screen(thread ? (spark > 0.93 || ring > 0.15 || drawing > 0.0 ? vec3(1.0) : pale.rgb) : color.rgb);
}
