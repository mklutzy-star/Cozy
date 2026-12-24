shader_type spatial;
render_mode cull_disabled;
// Window glass. The picture's alpha says how much each pane hides. From far
// off, where the rooms behind are not drawn, the glass turns solid.

#include "res://town/turning.gdshaderinc"
#include "res://flecks/noise.gdshaderinc"

uniform float clear_until = 26.0;
uniform float solid_from = 38.0;
// How brightly the panes shine to someone indoors. Turn it down at night.
uniform float daylight = 0.7;
// Which panes are broken, 1 or 0. The lead stays, and some of the glass in its corners.
uniform float broken[96];

varying flat float is_broken;

void vertex() {
	int which = int(UV2.x + 0.5) - 1;
	is_broken = which >= 0 ? broken[which] : 0.0;
	if (which >= 0) {
		VERTEX = moved(VERTEX, which);
		NORMAL = faced(NORMAL, which);
	}
}

// Where the glass has gone, in pixels of its picture. The rim of a hole is jagged.
bool is_hole(vec2 at) {
	vec2 pixel = floor(at);
	float edge = abs(fract((pixel.x + pixel.y) * 0.125) - 0.5) + abs(fract((pixel.x - pixel.y) * 0.17) - 0.5);
	return noise(pixel * 0.11) + (edge - 0.5) * 0.35 > 0.3;
}

void fragment() {
	vec4 pane = texture(picture, UV);
	if (is_broken > 0.5 && pane.a < 0.95 && is_hole(UV * vec2(textureSize(picture, 0)))) {
		discard;
	}
	ALBEDO = pane.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	ALPHA = mix(pane.a, 1.0, smoothstep(clear_until, solid_from, length(VERTEX)));
	if (!FRONT_FACING && pane.a < 0.95) {
		EMISSION = pane.rgb * daylight;
	}
}
