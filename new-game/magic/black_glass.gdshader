shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// Glass from a volcano, in flat faces. Each face is nearly black, and shines in one tone where
// the sky or the sun is where it looks: dark green, grey blue, and white for the sun.

// 1 as it sets, 0 once it is cold.
uniform float hot = 0.0;

varying vec3 place;
varying flat vec3 out_from;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_from = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 seen = normalize(place - CAMERA_POSITION_WORLD);
	vec3 off = reflect(seen, normalize(out_from));
	vec2 at = floor((place.xz + vec2(place.y * 0.7, place.y * 0.4)) * 24.0) / 24.0;
	float rough = (noise(at * 3.0) - 0.5) * 0.16;
	float facing = 1.0 - abs(dot(seen, normalize(out_from)));
	float sky = off.y + rough;
	vec3 color = vec3(0.035, 0.04, 0.05);
	color = sky > 0.12 ? vec3(0.075, 0.09, 0.10) : color;
	color = sky > 0.45 ? vec3(0.125, 0.155, 0.17) : color;
	color = sky > 0.72 ? vec3(0.20, 0.25, 0.29) : color;
	// At a flat angle it shines more.
	color = facing > 0.72 && sky > 0.0 ? mix(color, vec3(0.50, 0.60, 0.68), 0.55) : color;
	color = dot(off, normalize(vec3(0.45, 0.62, 0.35))) + rough * 0.3 > 0.95 ? vec3(0.95, 0.98, 1.0) : color;
	if (hot > 0.0) {
		float glow = hot * 1.4 - noise(at * 5.0) * 0.6;
		color = glow > 0.8 ? vec3(1.0, 0.86, 0.45) : (glow > 0.5 ? vec3(0.98, 0.48, 0.12) : (glow > 0.25 ? vec3(0.62, 0.17, 0.07) : color));
	}
	ALBEDO = for_screen(color);
}
