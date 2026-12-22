shader_type spatial;
render_mode cull_back, specular_disabled;
#include "res://magic/fx.gdshaderinc"
// The small trees of a small world. UV.x is 1 where it is leaf.

uniform vec3 leaves[3];
uniform vec3 bark = vec3(0.46, 0.33, 0.21);
uniform float snow = 0.0;

varying flat float own;
varying flat vec3 up_to;

void vertex() {
	own = INSTANCE_CUSTOM.x;
	up_to = NORMAL;
	VERTEX.xz += sin(TIME * 2.2 + own * 40.0) * 0.05 * VERTEX.y;
}

void fragment() {
	float tint = fract(own * 7.0 + hash(up_to.xz * 5.0) * 0.6);
	vec3 leaf = tint < 0.33 ? leaves[0] : (tint < 0.66 ? leaves[1] : leaves[2]);
	leaf = snow > 0.0 && up_to.y > 0.2 ? vec3(0.95, 0.98, 1.0) : leaf;
	ALBEDO = for_screen(mix(bark, leaf, step(0.5, UV.x)) * 0.74);
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.5, 1.0, smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION) / PI;
}
