shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// The streak behind a blade, in pixels of 4 cm and four flat tones. It wears away from the
// tail and from the side of the hand.
// UV is how old this place is, from 0 to 1, and how wide the streak is there. UV2 is how many
// metres the tip has come, and how far this place is from the tip.

#include "res://flecks/fx.gdshaderinc"

uniform vec3 light : source_color = vec3(1.0);
uniform vec3 pale : source_color = vec3(0.87, 0.93, 0.97);
uniform vec3 middle : source_color = vec3(0.66, 0.77, 0.86);
uniform vec3 dark : source_color = vec3(0.44, 0.55, 0.68);
uniform float wide = 0.4;

const float PIXEL = 0.04;

void fragment() {
	vec2 cell = floor(UV2 / PIXEL);
	float chance = hash(cell);
	// Along its edges only some of the pixels stick out.
	if ((cell.y < 0.0 || cell.y > floor(UV.y / PIXEL)) && hash(vec2(floor(cell.x / 2.0), cell.y)) < 0.5) {
		discard;
	}
	float age = floor(UV.x * 10.0) / 10.0;
	float across = (cell.y + 0.5) * PIXEL / wide;
	float left_of_it = (1.0 - age) * (1.0 - age);
	if (across > 0.12 + 0.95 * left_of_it - chance * 0.22 || chance > 1.25 - age * 1.05) {
		discard;
	}
	float tone = age * 2.4 + across * 1.9 + chance * 0.5;
	vec3 color = tone < 0.75 ? light : (tone < 1.45 ? pale : (tone < 2.2 ? middle : dark));
	ALBEDO = for_screen(color);
}
