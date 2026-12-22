shader_type canvas_item;
#include "res://magic/look/stars.gdshaderinc"
// Going through a door in space: stars fill the screen from where the door is, and then the
// other side opens in the middle of them.

// Everything is in pixels of the screen, but the last two go from 0 to 1.
uniform vec2 size = vec2(1280.0, 800.0);
uniform vec2 middle = vec2(640.0, 400.0);
uniform float full = 0.0;
uniform float clear = 0.0;

const float GRAIN = 5.0;

void fragment() {
	vec2 at = (floor(UV * size / GRAIN) + 0.5) * GRAIN;
	float time = stepped(TIME, 15.0);
	// Both edges are ragged, like the rim of the door.
	vec2 off = at - middle;
	float rag = hash(vec2(floor(atan(off.y, off.x) * 14.0), floor(time * 6.0))) * 46.0;
	float outer = full * (length(max(middle, size - middle)) + 60.0) - length(off) - rag;
	vec2 from_eye = at - size * 0.5;
	rag = hash(vec2(floor(atan(from_eye.y, from_eye.x) * 14.0), floor(time * 6.0) + 3.0)) * 46.0;
	float inner = length(from_eye) - clear * (length(size) * 0.5 + 60.0) + rag * step(0.001, clear);
	float edge = min(outer, clear > 0.0 ? inner : 1000.0);
	vec2 look = (clear > 0.0 ? from_eye : off) / 420.0;
	vec3 color = stars(look * (1.0 - 0.2 * full), look * -0.1 * (full + clear), 420.0 / GRAIN, time);
	// The nearest stars fly past on both sides, so fast that they are streaks.
	float far = length(look);
	float round_it = atan(look.y, look.x) / TAU + 0.5;
	for (float layer = 0.0; layer < 3.0; layer++) {
		float spokes = 34.0 + 19.0 * layer;
		float spoke = floor(round_it * spokes);
		float own = hash(vec2(spoke, 3.0 + layer));
		float head = fract(own * 7.0 + time * (0.8 + own * 0.7));
		head *= head * 3.2;
		float beside = abs(fract(round_it * spokes) - 0.5) / spokes * TAU * far;
		if (far < head && far > head * 0.66 && beside < 0.004 + 0.007 * head) {
			color = far > head * 0.9 ? vec3(0.94, 1.0, 1.0) : (own > 0.5 ? vec3(0.40, 0.94, 0.92) : vec3(0.56, 0.42, 0.98));
		}
	}
	color = edge < 9.0 ? vec3(0.90, 1.0, 1.0) : edge < 26.0 ? vec3(0.40, 0.94, 0.92) : edge < 38.0 ? vec3(0.56, 0.42, 0.98) : color;
	COLOR = vec4(color, step(0.0, edge));
}
