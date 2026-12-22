shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// Something that isn't there any more: a pale shape full of holes, that wavers
// and appears from the ground up.

// How high it has risen, in metres above `foot`.
uniform float rise = 100.0;
uniform float foot = 0.0;
uniform float alpha = 0.62;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float time = stepped(TIME, 12.0);
	VERTEX.x += sin(world.y * 9.0 + time * 4.0) * 0.008;
}

void fragment() {
	float high = world.y - foot;
	if (high > rise) {
		discard;
	}
	float time = stepped(TIME, 12.0);
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float band = noise(vec2(high * 6.0 - time * 1.3, (world.x + world.z) * 2.5));
	float solid = alpha * (0.5 + 0.55 * band) + (edge > 0.55 ? alpha * 0.55 : 0.0);
	if (!shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, solid)) {
		discard;
	}
	vec3 color = band > 0.5 ? vec3(0.80, 0.88, 1.0) : vec3(0.60, 0.72, 0.95);
	if (edge > 0.55 || high > rise - 0.05) {
		color = vec3(1.0);
	}
	ALBEDO = for_screen(color);
}
