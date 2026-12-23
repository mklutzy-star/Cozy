shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// The polished side of black glass. It shows what is before it, darker and a little green,
// in the squares of an old game. Too far off to see anything in it, it shows only the sky.

uniform sampler2D picture : filter_nearest, repeat_disable;
uniform vec2 squares = vec2(80.0, 112.0);
// How well anything can be seen in it.
uniform float clear = 0.0;
uniform float hot = 0.0;

void fragment() {
	vec2 at = chunky(UV, squares);
	vec3 far_off = at.y + (noise(at * vec2(5.0, 9.0)) - 0.5) * 0.3 < 0.5 ? vec3(0.16, 0.20, 0.23) : vec3(0.07, 0.085, 0.095);
	// The eye looks out from behind it, so left and right change places.
	vec3 shows_it = texture(picture, vec2(1.0 - at.x, at.y)).rgb;
	float light = dot(shows_it, vec3(0.3, 0.55, 0.15));
	shows_it = mix(vec3(light), shows_it, 0.72) * vec3(0.60, 0.68, 0.66) + vec3(0.012, 0.02, 0.022);
	vec3 color = mix(far_off, shows_it, clear);
	// Two bands of light lie across it.
	float band = fract(at.x * 0.8 + at.y * 0.55);
	color += vec3(0.05, 0.06, 0.065) * (step(0.18, band) - step(0.27, band) + step(0.31, band) - step(0.335, band));
	if (hot > 0.0) {
		float glow = hot * 1.4 - noise(at * 14.0) * 0.6;
		color = glow > 0.8 ? vec3(1.0, 0.86, 0.45) : (glow > 0.5 ? vec3(0.98, 0.48, 0.12) : (glow > 0.25 ? vec3(0.62, 0.17, 0.07) : color));
	}
	ALBEDO = for_screen(color);
}
