shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/plants.gdshaderinc"
#include "res://magic/look/look.gdshaderinc"
// The plants on a spell, from the same painted sheet as those that Growth grows. They
// point wherever they grow, and stir. INSTANCE_CUSTOM.z is which plant it is.

uniform float glow = 0.0;
uniform float frost = 0.0;
// The edges of the leaves smoulder.
uniform float embers = 0.0;

varying flat float which;
varying flat float own;

void vertex() {
	own = INSTANCE_CUSTOM.x;
	which = INSTANCE_CUSTOM.z;
	VERTEX.x += sin(TIME * 2.0 + own * 40.0) * 0.07 * VERTEX.y * VERTEX.y;
	VERTEX.z += cos(TIME * 1.6 + own * 23.0) * 0.05 * VERTEX.y * VERTEX.y;
}

void fragment() {
	vec4 leaf = plant(which, UV);
	if (leaf.a < 0.5) {
		discard;
	}
	vec3 color = leaf.rgb * mix(0.62, 1.0, smoothstep(0.0, 0.5, 1.0 - UV.y));
	vec3 shine = vec3(0.0);
	float light = dot(color, vec3(0.35, 0.5, 0.15));
	if (frost > 0.0 && fract(own * 7.3 + UV.y * 0.7) < frost) {
		color = vec3(0.82, 0.93, 1.0) * (light * 0.55 + 0.5);
	}
	if (embers > 0.0) {
		float lick = noise(vec2(UV.x * 9.0 + own * 30.0, UV.y * 7.0 + stepped(TIME, 12.0) * 2.2));
		float hot = (1.0 - UV.y) * 0.8 + lick * 0.7;
		if (hot > 0.98) {
			shine = hot > 1.18 ? vec3(1.0, 0.86, 0.42) : vec3(0.97, 0.46, 0.13);
			color = vec3(0.0);
		} else {
			color *= hot > 0.9 ? 0.25 : 0.8;
		}
	}
	// Petals are what is not green.
	float petal = smoothstep(0.02, 0.2, max(leaf.r, leaf.b) - leaf.g);
	shine += leaf.rgb * glow * mix(0.22, 1.0, petal);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = for_screen(color) * 0.7;
	EMISSION = for_screen(shine);
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.5, 1.0, smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION) / PI;
}
