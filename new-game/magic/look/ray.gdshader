shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/look/look.gdshaderinc"
// One straight ray of light: a white core with two steps of colour beside it, and motes
// that drift through. UV.y runs along it from 1 at its foot to 0 at its far end.

uniform vec3 tone = vec3(1.0, 0.86, 0.48);
// How long it is for its width, and how much it thins out towards each end.
uniform float along = 10.0;
uniform float head = 0.02;
uniform float tail = 0.05;
uniform float strong = 1.0;

varying flat float seed;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	MODELVIEW_MATRIX = facing(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX);
}

void fragment() {
	vec2 at = vec2(floor(UV.x * 20.0) + 0.5, floor(UV.y * along * 20.0) + 0.5) / vec2(20.0, along * 20.0);
	float side = abs(at.x - 0.5) * 2.0;
	float time = stepped(TIME, 14.0);
	float ends = smoothstep(0.0, head, at.y) * smoothstep(0.0, tail, 1.0 - at.y);
	float waves = noise(vec2(at.y * along * 1.1 + time * 5.0, seed * 9.0));
	float light = (side < 0.22 ? 1.0 : (side < 0.42 ? 0.7 : (side < 0.55 + 0.4 * waves ? 0.32 : 0.0))) * ends * strong;
	float mote = hash(vec2(floor(at.x * 20.0), floor(at.y * along * 20.0 + time * 12.0)));
	bool spark = mote > 0.988 && side < 0.95 && ends > 0.4;
	if (!spark && !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, light)) {
		discard;
	}
	ALBEDO = for_screen(spark || side < 0.22 ? vec3(1.0, 1.0, 0.94) : (side < 0.42 ? mix(tone, vec3(1.0), 0.4) : tone));
}
