shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/ward.gdshaderinc"
// A force field that light goes round: from outside you only see what is behind it, bent
// in big pixels, and a thin rim. The mesh and UV are those of field.gdshader.

uniform sampler2D behind : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec3 pale = vec3(0.90, 1.0, 1.0);
uniform vec3 tone = vec3(0.40, 0.94, 0.92);
uniform float grown = 1.0;
uniform float until = 1000.0;
uniform vec2 lines = vec2(0.0);

varying vec3 spot;

void vertex() {
	spot = VERTEX * length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	float from_pole = min(UV.y, 1.0 - UV.y) * 2.0;
	if (from_pole > grown * 1.1 || spot.y > until) {
		discard;
	}
	float time = stepped(TIME, 10.0);
	vec3 out_to = normalize(NORMAL);
	float rim = 1.0 - clamp(dot(out_to, normalize(VIEW)), 0.0, 1.0);
	float ring = rings(spot, 2.4, 1.2);
	// It bends more towards the rim, and trembles a little.
	vec2 cell = floor(UV * vec2(60.0, 40.0));
	float tremble = (hash(cell + floor(time * 4.0)) - 0.5) * 0.004;
	vec2 bend = out_to.xy * (0.012 + 0.10 * rim * rim) + tremble + out_to.xy * ring * 0.05;
	bend.x *= VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
	vec3 color = texture(behind, SCREEN_UV - bend).rgb;
	if (ring > 0.55 || rim > 0.93 && hash(cell) > 0.35 || grown < 1.0 && from_pole > grown * 1.1 - 0.1) {
		color = ring > 0.55 ? pale : mix(color, tone, 0.55);
	}
	ALBEDO = color;
}
