shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://magic/fx.gdshaderinc"
// The player's own drawing as lines of light. The lines light up in the order
// they were drawn, and then a brighter spark keeps running along them.
// ink: red is the line, green how near a line is, blue the order.

uniform sampler2D ink : filter_nearest, hint_default_black, repeat_disable;
uniform vec4 color : source_color = vec4(1.0);
uniform vec4 pale : source_color = vec4(1.0);
// The colour of each part of the drawing, if they are not all the same.
uniform sampler2D tints : source_color, filter_nearest, hint_default_white, repeat_disable;
uniform bool tinted = false;
// How much of the drawing is lit, 0 to 1.
uniform float drawn = 1.0;
uniform float fade = 1.0;
// How dark it is behind the lines, so that they show in daylight.
uniform float shade = 0.34;
// Turns the drawing within its sheet, for one that lies on uneven ground, where the
// mesh may be this much larger than the sheet, so that its corners fit when turned.
uniform float turn = 0.0;
uniform float room = 1.0;
// The share of the ring that is still to burn, as a fuse. Below 0 it doesn't.
uniform float fuse = -1.0;

void fragment() {
	vec2 at = (UV - 0.5) * room;
	at = vec2(at.x * cos(turn) - at.y * sin(turn), at.x * sin(turn) + at.y * cos(turn));
	float out_by = length(at);
	if (max(abs(at.x), abs(at.y)) > 0.499) {
		discard;
	}
	vec3 line = texture(ink, at + 0.5).rgb;
	vec3 glows = color.rgb;
	vec3 shines = pale.rgb;
	if (tinted) {
		glows = texture(tints, at + 0.5).rgb;
		shines = mix(glows, vec3(1.0), 0.42);
	}
	bool lit = line.r > 0.5 && line.b <= drawn;
	float behind = shade * (1.0 - smoothstep(0.3, 0.46, out_by)) * drawn;
	float halo = smoothstep(0.1, 0.62, line.g) * 0.55 * clamp(drawn * 1.5 - 0.2, 0.0, 1.0);
	float spark = fract(line.b - TIME * 0.8);
	// The ring burns clockwise from the top.
	float to_go = fract(atan(at.x, -at.y) / 6.2832) - (1.0 - fuse);
	if (fuse >= 0.0 && out_by > 0.385 && to_go < 0.012 && line.g > 0.3) {
		if (to_go > -0.012) {
			ALBEDO = vec3(1.0, 0.97, 0.85);
			ALPHA = fade;
		} else if (line.r > 0.5) {
			// Behind the flame it glows for a moment, and then it is char.
			ALBEDO = to_go > -0.035 ? mix(shines, vec3(1.0, 0.45, 0.1), 0.7) : vec3(0.09, 0.07, 0.06);
			ALPHA = fade * 0.75;
		} else {
			discard;
		}
	} else if (lit) {
		ALBEDO = spark > 0.84 || line.b > drawn - 0.1 && drawn < 1.0 ? mix(shines, vec3(1.0), 0.55) : shines;
		ALPHA = fade;
	} else {
		float both = halo + behind * (1.0 - halo);
		ALBEDO = mix(vec3(0.03, 0.035, 0.08), glows, halo / max(both, 0.001));
		ALPHA = both * fade;
	}
}
