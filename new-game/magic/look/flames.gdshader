shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/look/look.gdshaderinc"
// Tongues of fire, each one instance, that point wherever their instance does. The
// picture of each is as small as the one of `flame.gdshader`.

// From the heart to the edge.
uniform vec3 tones[4];
uniform float fast = 1.0;
// 0 for a flame in the air, which is round below.
uniform float foot = -0.12;
// Big flames have more pixels, but not as many as they are big.
uniform vec2 pixels = vec2(16.0, 24.0);

varying flat float seed;

void vertex() {
	seed = INSTANCE_CUSTOM.x * 17.0;
	MODELVIEW_MATRIX = facing(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX);
}

void fragment() {
	vec2 at = chunky(vec2(UV.x, 1.0 - UV.y), pixels);
	float time = stepped(TIME * fast, 15.0) + seed;
	float sway = (noise(vec2(at.y * 2.2 - time * 2.4, seed)) - 0.5) * at.y * 0.95;
	float side = (at.x - 0.5) * 2.0 - sway;
	float wide = 0.78 * smoothstep(foot, 0.2, at.y) * pow(max(1.0 - at.y, 0.0), 0.62);
	float lick = noise(vec2(side * 2.3 + seed * 3.0, at.y * 3.2 - time * 3.1)) * 0.62 + noise(vec2(side * 5.5, at.y * 7.0 - time * 5.2 + seed)) * 0.38;
	float heat = (1.0 - abs(side) / max(wide, 0.001)) * (1.12 - at.y * 0.62) + (lick - 0.52) * (0.35 + at.y * 1.7);
	if (heat < 0.06) {
		discard;
	}
	ALBEDO = for_screen(heat > 0.72 ? tones[0] : (heat > 0.46 ? tones[1] : (heat > 0.2 ? tones[2] : tones[3])));
}
