shader_type spatial;
render_mode cull_disabled, specular_disabled;
// The ink on the page that is open in the detective's hand. As a spell is cast the lines
// burn off the paper, each in the way of its element, and then they seep back.
// ink: red is the line, green how near a line is, blue the order it was drawn in.
// tints: the colour of the nearest mark, and in the alpha which element it is.
// inks: the colour of the pen that drew the nearest mark, which the line has while it is dry.

const int FIRE = 1;
const int EARTH = 2;
const int WATER = 3;
const int NATURE = 4;
const int WIND = 5;
const int BRIGHT = 6;
const int NIGHT = 7;

uniform sampler2D ink : filter_nearest, hint_default_black, repeat_disable;
uniform sampler2D tints : source_color, filter_nearest, hint_default_black, repeat_disable;
uniform sampler2D inks : source_color, filter_nearest, hint_default_black, repeat_disable;
// From 0 to 1 the lines burn away, and from 1 to 2 they come back.
uniform float burn = 0.0;

float hash(vec2 at) {
	return fract(sin(dot(floor(at), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 tint = texture(tints, UV);
	int which = int(round(tint.a * 9.0));
	float going = min(burn, 1.0);
	vec2 at = UV;
	if (which == WIND) {
		// It blows off the page in shreds.
		at.x -= going * going * 0.12 * (hash(vec2(1.0, UV.y * 40.0)) + 0.4);
	}
	vec3 drawn = texture(ink, at).rgb;
	if (which == WATER) {
		// It runs.
		for (int n = 1; n < 5; n++) {
			drawn.r = max(drawn.r, texture(ink, UV - vec2(0.0, float(n) * 0.03 * going)).r);
		}
	}
	float speck = hash(UV * 48.0);
	vec3 dry = texture(inks, UV).rgb;
	vec3 color = dry;
	float lit = smoothstep(0.0, 0.14, going);
	bool shown = drawn.r > 0.5;
	float glow = 0.0;
	if (burn > 1.0) {
		// The ink comes back up out of the paper, in the order it was drawn.
		float back = (burn - 1.0) * 1.25 - drawn.b;
		shown = shown && back > 0.0;
		color = mix(tint.rgb * 0.6, dry, clamp(back * 4.0, 0.0, 1.0));
	} else if (burn > 0.0) {
		float gone = clamp((going - 0.25) / 0.75, 0.0, 1.0);
		color = mix(dry, tint.rgb, lit);
		glow = lit * (1.0 - gone);
		if (which == FIRE) {
			// It eats outwards from the lines, and leaves char behind for a moment.
			bool char_here = drawn.g > 0.75 - 0.5 * going && speck > 0.3;
			color = shown && gone < 0.5 ? color : vec3(0.16, 0.1, 0.07);
			glow *= shown && gone < 0.5 ? 1.0 : 0.0;
			shown = (shown || char_here) && speck > gone * 1.1 - 0.1;
		} else if (which == EARTH) {
			shown = shown && hash(UV * 22.0) > gone;
		} else if (which == NATURE) {
			// Green creeps out from the lines before it wilts.
			shown = (shown || drawn.g > 0.8 - 0.45 * going && speck > 0.6) && speck > gone * 1.1 - 0.1;
		} else if (which == BRIGHT) {
			color = mix(color, vec3(1.0), going);
			shown = shown && gone < 0.9;
		} else if (which == NIGHT) {
			// A blot that spreads, and then draws in to nothing.
			color = vec3(0.07, 0.05, 0.12);
			glow = 0.0;
			shown = drawn.g > mix(0.62, 0.3, sin(going * 3.14159)) && gone < 0.95 && drawn.g > gone * 0.9;
		} else {
			shown = shown && speck > gone * 1.1 - 0.1;
		}
	}
	if (!shown) {
		discard;
	}
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
	EMISSION = (OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2))) * glow * 1.6;
}
