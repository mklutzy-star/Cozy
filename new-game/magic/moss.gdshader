shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/plants.gdshaderinc"
// Moss creeping over stone from where Quicken landed. It fills the hollows first
// and has a ragged edge.

uniform float grown = 0.0;
uniform float wither = 0.0;
uniform float seed = 0.0;

void fragment() {
	vec2 at = (floor(UV * 64.0) + 0.5) / 64.0;
	float inside = grown * 1.05 - length(at - 0.5) * 2.0 - (noise(at * 9.0 + seed) - 0.25) * 0.75;
	if (inside < 0.0 || !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, 0.4 + inside * 4.0)) {
		discard;
	}
	vec3 color = plant(17.0, fract(at * 3.0)).rgb * vec3(0.72, 0.74, 0.62);
	color *= 0.72 + 0.45 * noise(at * 7.0 + seed * 1.7);
	if (inside < 0.09) {
		color *= 0.7;
	}
	color = mix(color, vec3(0.62, 0.50, 0.30) * (0.5 + dot(color, vec3(0.5))), wither);
	ALBEDO = for_screen(color) * 0.62;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.5, 1.0, smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION) / PI;
}
