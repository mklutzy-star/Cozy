shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/look/look.gdshaderinc"
// The ring that runs out over the ground: tongues of whatever is in it, in its own tones,
// that stand on a hoop. UV.x runs round the hoop and UV.y from its foot at 0 to its top.

const int MOST = 8;
// Four tones for each of the elements in it, and how many there are.
uniform vec3 tones[32];
uniform int many = 1;
uniform float high = 1.0;

varying float round_it;
varying float up;

void vertex() {
	// How far round it is in metres, so that the tongues stay as wide while it grows.
	round_it = UV.x;
	up = UV.y;
}

void fragment() {
	float around = TAU * length(MODEL_MATRIX[0].xyz);
	float count = max(floor(around / 0.2), 8.0);
	float time = stepped(TIME, 14.0);
	vec3 color = vec3(0.0);
	bool found = false;
	for (int layer = 0; layer < 2; layer++) {
		float place = round_it * count + float(layer) * 0.5;
		place = (floor(place * 7.0) + 0.5) / 7.0;
		float height = (floor(up * 16.0) + 0.5) / 16.0;
		float cell = floor(place + (noise(vec2(place * 1.7, height * 3.0 - time * 2.6)) - 0.5) * 0.6 * height);
		float mine = hash(vec2(mod(cell, count), 3.0 + float(layer)));
		float off = abs(fract(place) - 0.5) * 2.0;
		float tall = (0.5 + 0.5 * mine) * (0.86 + 0.14 * sin(time * 7.0 + mine * 30.0)) * (layer == 0 ? 1.0 : 0.72);
		float deep = pow(max(1.0 - height / tall, 0.0), 0.6) * 1.25 - off;
		if (deep > 0.0) {
			int kind = int(hash(vec2(mod(cell, count), 9.0)) * float(many)) * 4;
			color = tones[kind + (deep > 0.8 ? 0 : (deep > 0.5 ? 1 : (deep > 0.2 ? 2 : 3)))];
			found = true;
		}
	}
	if (!found) {
		discard;
	}
	ALBEDO = for_screen(color);
}
