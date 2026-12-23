shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://flecks/fx.gdshaderinc"
// A puff of smoke, steam or dust in three flat tones that wears away from its
// edges. For particles: their colour gives the tone and their age the wear.

varying vec4 tone;
varying float kind;

void vertex() {
	mat4 turned = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float size = length(MODEL_MATRIX[0].xyz);
	// CPUParticles3D puts a particle's angle in CUSTOM.x and its age in CUSTOM.y.
	float angle = INSTANCE_CUSTOM.x;
	turned = turned * mat4(vec4(cos(angle), -sin(angle), 0.0, 0.0), vec4(sin(angle), cos(angle), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * turned * mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	tone = COLOR;
	kind = fract(float(INSTANCE_ID) * 0.618);
}

void fragment() {
	vec2 at = chunky(UV, vec2(14.0)) - 0.5;
	float lumps = noise(at * 5.5 + kind * 40.0) * 0.6 + noise(at * 11.0 + kind * 20.0) * 0.4;
	float body = 1.0 - length(at) * 2.0 + (lumps - 0.5) * 0.75;
	float worn = 1.0 - tone.a;
	if (body < 0.18 + worn * 0.75 || !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, 0.35 + body - worn * 0.5)) {
		discard;
	}
	// Lit from above.
	float light = (0.5 - at.y) * 0.7 + lumps * 0.5;
	ALBEDO = for_screen(tone.rgb * (light > 0.72 ? 1.0 : (light > 0.45 ? 0.86 : 0.7)));
}
