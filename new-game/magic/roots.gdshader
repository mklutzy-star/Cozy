shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/plants.gdshaderinc"
// Roots that grow over something. UV.y is how far along a root a corner is, UV2 how thick it
// is there and how long all of it is, both in metres.

uniform float grown = 1.0;
uniform float burnt = 0.0;

varying float along;

void vertex() {
	along = UV.y;
	// Thin at the tip that is growing, and nothing beyond it.
	float there = clamp((grown * 1.12 - UV.y) / 0.12, 0.0, 1.0);
	VERTEX -= NORMAL * UV2.x * (1.0 - there * (1.0 - 0.3 * burnt));
}

void fragment() {
	if (along > grown * 1.12) {
		discard;
	}
	vec2 at = vec2(UV.x * 2.0, along * UV2.y * 4.0);
	vec3 bark = plant(16.0, fract(at)).rgb;
	float light = dot(bark, vec3(0.35, 0.5, 0.15));
	// The bark of a root is half earth, and still green at the end.
	vec3 color = mix(vec3(0.52, 0.38, 0.25) * (light * 1.5 + 0.35), bark, smoothstep(0.62, 1.0, along) * 0.6);
	float black = smoothstep(0.0, 0.7, burnt * 1.7 - hash(floor(at * 6.0)) * 0.7);
	ALBEDO = for_screen(mix(color, vec3(0.08, 0.07, 0.07), black)) * 0.7;
	EMISSION = for_screen(vec3(1.0, 0.42, 0.10)) * step(0.05, black) * step(black, 0.75) * step(0.4, hash(floor(at * 9.0)));
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.42, 1.0, smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION) / PI;
}
