shader_type spatial;
render_mode vertex_lighting, specular_disabled;
#include "res://magic/fx.gdshaderinc"
// A plain ball in the colours of what is in it. Every element has a patch of its own,
// as large as its share.

uniform vec4 inks[8] : source_color;
uniform vec4 pale[8] : source_color;
uniform float shares[8];
// How much of its own light it has.
uniform float shines = 0.3;

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec3 at = (floor(spot * 7.0) + 0.5) / 7.0;
	float time = stepped(TIME, 10.0) * 0.35;
	float most = -1.0;
	int which = 0;
	for (int n = 0; n < 8; n++) {
		if (shares[n] > 0.001) {
			vec2 own = vec2(at.x + at.z * 0.7 + float(n) * 5.17, at.y - at.z * 0.6 + float(n) * 2.31 - time);
			float here = noise(own * 1.7) + 0.35 * noise(own * 4.1 + 3.0) + min(shares[n], 1.0) * 0.8;
			if (here > most) {
				most = here;
				which = n;
			}
		}
	}
	vec3 color = fract(most * 5.0) > 0.86 ? pale[which].rgb : inks[which].rgb * (fract(most * 5.0) < 0.45 ? 1.0 : 0.88);
	ALBEDO = for_screen(color * mix(0.85, 0.35, shines));
	EMISSION = for_screen(color * shines);
}
