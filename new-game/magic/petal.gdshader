shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/plants.gdshaderinc"
// Loose petals, spinning as they fall: one quarter of the petal cell each. Any
// other cell, such as a leaf, is used whole.

uniform float cell = 23.0;

varying flat float kind;

void vertex() {
	kind = floor(hash(vec2(float(INSTANCE_ID), 3.0)) * 4.0);
	// Turned to face the camera, but tumbling.
	float turn = INSTANCE_CUSTOM.x + TIME * 2.0 + float(INSTANCE_ID);
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 middle = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	vec2 at = VERTEX.xy * vec2(cos(turn * 1.7), 1.0);
	at = vec2(at.x * cos(turn) - at.y * sin(turn), at.x * sin(turn) + at.y * cos(turn)) * size;
	POSITION = PROJECTION_MATRIX * vec4(middle + vec3(at, 0.0), 1.0);
}

void fragment() {
	vec4 color = plant(cell, cell > 22.5 ? (UV + vec2(mod(kind, 2.0), floor(kind / 2.0))) * 0.5 : UV);
	if (color.a < 0.5) {
		discard;
	}
	ALBEDO = for_screen(color.rgb) * 0.92;
}
