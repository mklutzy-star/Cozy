shader_type spatial;
// The wooden and iron parts of doors and windows, all drawn in one go.

#include "res://town/turning.gdshaderinc"

void vertex() {
	int which = int(UV2.x + 0.5) - 1;
	if (which >= 0) {
		VERTEX = moved(VERTEX, which);
		NORMAL = faced(NORMAL, which);
	}
}

void fragment() {
	ALBEDO = texture(picture, UV).rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
}
