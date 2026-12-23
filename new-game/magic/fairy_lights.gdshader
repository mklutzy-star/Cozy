shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://magic/fx.gdshaderinc"
// Small lights: one white pixel, a bulb of colour round it, and a glow round that which can
// be seen through. Every one has its own time at which it twinkles: then it is a star for a
// moment. INSTANCE_CUSTOM: which colour, when it twinkles, and how big it is.

const float PIXEL = 0.026;

// The tone round the heart and the one at the rim, for each colour.
uniform vec3 tones[6];
uniform float lit = 1.0;

varying flat vec4 its;

void vertex() {
	its = INSTANCE_CUSTOM;
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec4 seen = VIEW_MATRIX * vec4(at, 1.0);
	seen.xy += VERTEX.xy * PIXEL * 9.0;
	// A little in front of the leaf that it hangs on.
	seen.xyz *= 1.0 - 0.04 / max(length(seen.xyz), 0.2);
	POSITION = PROJECTION_MATRIX * seen;
}

void fragment() {
	ivec2 at = ivec2(floor(UV * 9.0)) - 4;
	int off = max(abs(at.x), abs(at.y));
	int along = min(abs(at.x), abs(at.y));
	float time = stepped(TIME, 8.0);
	float beat = fract(time * mix(0.14, 0.3, its.z) + its.y);
	bool twinkles = beat < 0.1;
	bool is_dim = beat > 0.55 && beat < 0.72;
	int far = off * off + along * along;
	float hides = far > 16 ? 0.0 : (far > 9 ? 0.10 : (far > 4 ? 0.20 : 0.34));
	int which = int(its.x + 0.5) * 2;
	vec3 color = tones[which + 1];
	if (far < 2 || (twinkles && along == 0 && off < 4)) {
		color = far == 0 || (twinkles && off < 2) ? vec3(1.0) : tones[which];
		hides = 1.0;
	} else if (is_dim) {
		hides *= 0.4;
	}
	if (hides <= 0.0 || lit < its.y * 0.9 + 0.05) {
		discard;
	}
	ALBEDO = for_screen(is_dim ? color * 0.82 : color);
	ALPHA = hides;
}
