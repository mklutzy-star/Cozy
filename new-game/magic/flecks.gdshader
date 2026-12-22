shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// Small bits that ride round and up in a whirlwind. Each is one instance.

uniform float tall = 2.5;
uniform float wide = 1.0;
uniform float spin = 1.5;
uniform vec2 lean = vec2(0.0);
uniform vec4 pale = vec4(1.0);
uniform vec4 dark = vec4(1.0);

varying flat float kind;

void vertex() {
	kind = hash(vec2(float(INSTANCE_ID), 3.7));
	float other = hash(vec2(float(INSTANCE_ID), 9.1));
	float high = fract(TIME * mix(0.35, 0.8, other) + kind);
	float angle = TAU * (kind * 7.0 + TIME * spin * mix(0.7, 1.2, other));
	float out_to = whirl_wide(high) * wide * mix(0.8, 1.25, other);
	vec2 middle = whirl_sway(high, TIME, lean);
	vec3 at = vec3(cos(angle) * out_to + middle.x, high * tall, sin(angle) * out_to + middle.y);
	float size = mix(0.018, 0.05, fract(kind * 13.0)) * smoothstep(0.0, 0.1, high) * (1.0 - smoothstep(0.85, 1.0, high));
	float tumble = TIME * mix(4.0, 11.0, other) + kind * 9.0;
	vec2 corner = mat2(vec2(cos(tumble), sin(tumble)), vec2(-sin(tumble), cos(tumble))) * (VERTEX.xy * vec2(size, size * 1.7));
	vec4 seen = MODELVIEW_MATRIX * vec4(at, 1.0);
	seen.xy += corner * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * seen;
}

void fragment() {
	ALBEDO = for_screen(kind > 0.5 ? pale.rgb : dark.rgb);
}
