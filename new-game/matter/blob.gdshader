shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// A ball of water that wobbles as it hangs in the air: flat bands of blue with
// a pale rim and one highlight.

uniform float wobble = 0.12;
uniform vec3 deep = vec3(0.24, 0.47, 0.70);
uniform vec3 mid = vec3(0.45, 0.72, 0.89);
uniform vec3 pale = vec3(0.86, 0.95, 1.0);

void vertex() {
	vec3 at = VERTEX * 6.0 / max(length(VERTEX), 0.001);
	float swell = sin(at.x + TIME * 6.0) + sin(at.y * 1.3 - TIME * 7.5) + sin(at.z * 1.1 + TIME * 5.0);
	VERTEX *= 1.0 + wobble * swell / 3.0;
}

void fragment() {
	float facing = dot(normalize(NORMAL), VIEW);
	float shine = dot(normalize(NORMAL), normalize(vec3(-0.45, 0.6, 0.7)));
	float swirl = noise(chunky(UV, vec2(18.0, 10.0)) * vec2(10.0, 6.0) + vec2(TIME * 0.7, TIME * 1.3));
	vec3 color = facing < 0.38 ? pale : (facing + (swirl - 0.5) * 0.5 < 0.72 ? mid : deep);
	color = shine > 0.95 ? vec3(1.0) : color;
	ALBEDO = for_screen(color);
	ALPHA = facing < 0.38 || shine > 0.95 ? 0.95 : 0.8;
}
