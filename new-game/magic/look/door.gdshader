shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// A way through to somewhere else: a round hole full of stars that lie far behind it,
// inside a rim of broken lines of force. The mesh is a square, UV from corner to corner.

uniform vec3 pale = vec3(0.90, 1.0, 1.0);
uniform vec3 tone = vec3(0.40, 0.94, 0.92);
uniform vec3 deep = vec3(0.56, 0.42, 0.98);

varying vec3 across;
varying vec3 upward;

void vertex() {
	across = normalize((MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	upward = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	at.y = -at.y;
	float far = length(at);
	float time = stepped(TIME, 12.0);
	float round_it = atan(at.y, at.x) / TAU + 0.5;
	float edge = 0.86;
	vec3 color;
	if (far < edge) {
		vec3 out_to = normalize(-VIEW);
		vec2 slide = vec2(dot(out_to, across), dot(out_to, upward));
		color = mix(vec3(0.02, 0.02, 0.07), vec3(0.11, 0.07, 0.26), noise(at * 2.4 + slide * 2.0 + time * 0.05));
		for (int n = 1; n < 4; n++) {
			vec2 cell = floor((at + slide * float(n) * 0.9) * 15.0 / float(n) * 1.4);
			float star = hash(cell + float(n) * 17.0);
			if (star > 0.955) {
				color = fract(star * 71.0 + time * 0.3) > 0.3 ? pale : tone * 0.8;
			}
		}
		if (far > edge - 0.07) {
			color = deep;
		}
	} else {
		float strand = floor(round_it * 46.0);
		float reach = edge + (0.05 + 0.13 * hash(vec2(strand, floor(time * 5.0))));
		if (far > reach || far > 1.0) {
			discard;
		}
		color = far < edge + 0.045 ? pale : (hash(vec2(strand, 3.0)) > 0.45 ? tone : deep);
	}
	ALBEDO = for_screen(color);
}
