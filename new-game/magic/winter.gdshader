shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// Snow that lies on something as it stands: on what faces up most of all, in small flat
// squares. It is drawn over what the thing looks like. Leaves are pictures on cards, and
// there it lies only where a leaf is.

// How much of it lies there, from 0 to 1.
uniform float lies = 1.0;
uniform sampler2D leaf_cards : filter_linear_mipmap, repeat_disable;
uniform bool has_cards = false;

varying vec3 place;
varying vec3 faces;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	faces = normalize(mat3(MODEL_MATRIX) * NORMAL);
	VERTEX += NORMAL * 0.012;
	if (has_cards) {
		// They go with the wind, as leaves.gdshader has it.
		VERTEX.x += sin(TIME * 1.3 + place.x * 0.4 + place.z * 0.3) * 0.02 * VERTEX.y;
	}
}

void fragment() {
	if (has_cards && texture(leaf_cards, UV).a < 0.4) {
		discard;
	}
	vec3 cell = floor(place * 22.0);
	float grain = hash(cell.xz + cell.y * 7.3);
	float up = 0.5 + 0.5 * faces.y;
	if (grain > lies * (has_cards ? 0.05 + 0.8 * up : 0.45 + 0.75 * up)) {
		discard;
	}
	ALBEDO = for_screen(grain < 0.22 ? vec3(1.0) : (grain < 0.62 ? vec3(0.9, 0.945, 0.985) : vec3(0.76, 0.86, 0.95)));
}
