shader_type canvas_item;
// The inks of a spell, run together under a round glass like marbled paper. Every
// element has an ink of its own, and as much room as its share.

uniform vec4 inks[8] : source_color;
uniform vec4 pale[8] : source_color;
uniform float shares[8];

const float ACROSS = 72.0;

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 in_cell = fract(at);
	in_cell = in_cell * in_cell * (3.0 - 2.0 * in_cell);
	float low = mix(hash(cell), hash(cell + vec2(1.0, 0.0)), in_cell.x);
	float high = mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), in_cell.x);
	return mix(low, high, in_cell.y);
}

void fragment() {
	vec2 at = (floor(UV * ACROSS) + 0.5) / ACROSS * 2.0 - 1.0;
	float out_by = length(at);
	if (out_by > 1.0) {
		discard;
	}
	float time = floor(TIME * 12.0) / 12.0;
	// Stirred, and the nearer the middle the further round.
	float turn = time * 0.22 + 2.1 * (1.0 - out_by);
	vec2 there = vec2(at.x * cos(turn) - at.y * sin(turn), at.x * sin(turn) + at.y * cos(turn));
	there += 0.6 * vec2(noise(there * 1.9 + time * 0.16), noise(there * 1.9 + 7.3 - time * 0.13));
	float most = -1.0;
	float next = -1.0;
	int which = -1;
	for (int n = 0; n < 8; n++) {
		if (shares[n] > 0.001) {
			vec2 own = there + vec2(float(n) * 5.17, float(n) * 2.31);
			float here = noise(own * 2.2) + 0.4 * noise(own * 5.3 + 3.0) + min(shares[n], 1.0) * 0.8;
			if (here > most) {
				next = most;
				most = here;
				which = n;
			} else {
				next = max(next, here);
			}
		}
	}
	vec3 color = vec3(0.82, 0.76, 0.6);
	if (which >= 0) {
		// Pale veins where one ink meets another, and rings within each.
		float vein = next < 0.0 ? 1.0 : most - next;
		float rings = fract(most * 5.0);
		color = inks[which].rgb * (rings < 0.5 ? 1.0 : 0.86);
		if (vein < 0.05 || rings > 0.93) {
			color = pale[which].rgb;
		}
	}
	// It is deeper at the edge.
	color *= 1.0 - 0.5 * smoothstep(0.7, 1.0, out_by);
	COLOR = vec4(color, 1.0);
}
