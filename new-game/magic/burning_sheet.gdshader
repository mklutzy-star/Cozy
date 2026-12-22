shader_type spatial;
render_mode unshaded, cull_disabled;
// A sheet of paper with a mark on it. Each element burns the drawing its own way.
// ink: red is the line, green how near a line is, blue the order it was drawn in.

const int FIRE = 0;
const int WATER = 1;
const int EARTH = 2;
const int WIND = 3;
const int SPIRIT = 4;
const int BARRIER = 5;
const int NATURE = 6;

uniform sampler2D ink : filter_nearest, hint_default_black, repeat_disable;
uniform vec4 glow : source_color = vec4(1.0);
uniform int element = 0;
// How far the drawing has burnt, 0 to 1.
uniform float burn = 0.0;
// For papers that last: how much of the drawing has gone, leaving holes.
uniform float spent = 0.0;
// Only the lines burn, whatever the element, and the paper stays whole.
uniform bool keeps = false;

float hash(vec2 at) {
	return fract(sin(dot(floor(at), vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	if (element == WATER && !keeps) {
		// The sheet goes limp.
		VERTEX.z -= burn * burn * (0.125 - VERTEX.y) * abs(VERTEX.x) * 4.0;
		VERTEX.x *= 1.0 - 0.25 * burn;
	}
}

void fragment() {
	vec3 drawn = texture(ink, UV).rgb;
	float speck = hash(UV * 32.0);
	vec3 color = vec3(0.85, 0.77, 0.57) * (0.94 + 0.06 * speck);
	float lit = smoothstep(0.0, 0.2, burn);
	vec3 line = mix(vec3(0.1, 0.13, 0.21), glow.rgb, lit);

	if (element == WATER && !keeps) {
		for (int n = 1; n < 6; n++) {
			drawn.r = max(drawn.r, texture(ink, UV - vec2(0.012 * sin(UV.y * 40.0), float(n) * 0.05 * burn)).r);
		}
		color = mix(color, vec3(0.55, 0.6, 0.62), burn * 0.7);
	} else if (element == EARTH) {
		color = mix(color, vec3(0.75, 0.6, 0.45), burn * 0.8);
	} else if (element == NATURE || element == BARRIER) {
		// Roots or frost creep out from the lines.
		if (drawn.g > 0.62 - 0.42 * burn && speck > 0.45) {
			color = mix(color, glow.rgb, 0.65 * lit);
		}
	}
	if (drawn.r > 0.5) {
		color = line;
		if (element == EARTH && burn > 0.35 && hash(UV * 20.0) > 0.7) {
			color *= 0.55;
		}
		if (element == WIND && burn > 0.55 && !keeps) {
			discard;
		}
		if (spent > 0.0 && drawn.b < spent) {
			discard;
		}
	}

	if (keeps) {
		// The paper browns, or bleaches, beside the lines.
		if (drawn.r <= 0.5 && drawn.g > 0.3 && speck > 0.35) {
			color = mix(color, glow.rgb * 0.55, 0.5 * lit);
		}
	} else if (element == FIRE && burn > 0.2) {
		// From the middle outward.
		float front = (burn - 0.2) * 1.45 - length(UV - 0.5) - speck * 0.14;
		if (front > 0.0) {
			discard;
		} else if (front > -0.05) {
			color = glow.rgb;
		} else if (front > -0.13) {
			color = vec3(0.24, 0.17, 0.13);
		}
	} else if (element == EARTH && hash(UV * 9.0) < (burn - 0.45) * 1.9) {
		discard;
	}
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
}
