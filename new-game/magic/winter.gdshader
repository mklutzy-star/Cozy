shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
#include "res://magic/fx.gdshaderinc"
// Snow that lies on something as it stands: on what faces up most of all, in small flat
// squares. It is drawn over what the thing looks like.

// How much of it lies there, from 0 to 1.
uniform float lies = 1.0;

varying vec3 place;
varying vec3 faces;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	faces = normalize(mat3(MODEL_MATRIX) * NORMAL);
	VERTEX += NORMAL * 0.012;
}

void fragment() {
	vec3 cell = floor(place * 16.0);
	float grain = hash(cell.xz + cell.y * 7.3);
	float up = 0.5 + 0.5 * faces.y;
	if (grain > lies * (0.45 + 0.75 * up)) {
		discard;
	}
	ALBEDO = for_screen(grain < 0.22 ? vec3(1.0) : (grain < 0.62 ? vec3(0.9, 0.945, 0.985) : vec3(0.76, 0.86, 0.95)));
}
