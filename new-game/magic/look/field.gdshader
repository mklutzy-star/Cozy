shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/ward.gdshaderinc"
// A force field: clear, with lines of force that run from pole to pole, broken into
// short bits like the iron filings that Faraday strewed over his magnets. UV.y runs from
// pole to pole and UV.x round it. Rings run over it from where something touches it.

uniform vec3 pale = vec3(0.90, 1.0, 1.0);
uniform vec3 tone = vec3(0.40, 0.94, 0.92);
uniform vec3 deep = vec3(0.56, 0.42, 0.98);
// How many lines there are round it and bits along each, if it isn't a ball.
uniform vec2 lines = vec2(0.0);
// How much of it is there, from its poles to its middle.
uniform float grown = 1.0;
// A bar has grown as far as this, in metres from its middle.
uniform float until = 1000.0;
// What is in it: a colour, and how much of that there is.
uniform vec4 fill = vec4(0.0);
// A boiler that will burst soon is at 1.
uniform float hot = 0.0;
// Time stands still in it.
uniform float stopped = 0.0;

// In metres from its middle.
varying vec3 spot;
// How many lines there are round it, and how many bits along each. A big one has more.
varying flat vec2 cells;

void vertex() {
	float radius = length(MODEL_MATRIX[0].xyz);
	spot = VERTEX * radius;
	cells = lines.x > 0.0 ? lines : vec2(floor(clamp(18.0 + radius * 20.0, 14.0, 96.0) / 4.0) * 4.0, clamp(8.0 + radius * 14.0, 9.0, 60.0));
}

void fragment() {
	// The lines spring up from both poles and meet in the middle.
	float from_pole = min(UV.y, 1.0 - UV.y) * 2.0;
	if (from_pole > grown * 1.1 || spot.y > until) {
		discard;
	}
	float time = stepped(TIME, 12.0) * (1.0 - stopped) * (1.0 + 2.0 * step(0.5, hot));
	// Fewer lines show near the poles, where they would crowd.
	float fan = sin(UV.y * PI);
	float many = cells.x * (fan > 0.62 ? 1.0 : (fan > 0.3 ? 0.5 : 0.25));
	float line = UV.x * many;
	float which = floor(line);
	float off = abs(fract(line) - 0.5);
	float bit = UV.y * cells.y + hash(vec2(which, many)) * 9.0 - time * (0.8 + hash(vec2(which, 2.0)));
	float there = step(0.3, hash(vec2(which, floor(bit)))) * step(0.16, fract(bit));
	float wide = 0.17 + 0.12 * hash(vec2(which, 5.0));
	float strand = off < wide ? there : 0.0;
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float ring = rings(spot, 2.4, 1.2);
	float light = 0.03 + strand * (0.34 + 0.5 * rim) + smoothstep(0.62, 1.0, rim) * 0.8;
	light *= FRONT_FACING ? 1.0 : 0.5;
	light = max(light, ring);
	if (grown < 1.0 && from_pole > grown * 1.1 - 0.12 || spot.y > until - 0.05) {
		light = max(light, 0.75);
	}
	if (shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, light)) {
		float hue = noise(vec2(UV.x * 5.0, UV.y * 3.0 - time * 0.3));
		vec3 color = mix(hue > 0.56 ? deep : tone, vec3(1.0, 0.42, 0.16), step(hash(vec2(which, 7.0)), hot * 1.05 - 0.05));
		ALBEDO = for_screen(ring > 0.4 || rim > 0.9 || strand > 0.5 && hash(vec2(which, floor(bit) + 3.0)) > 0.8 ? pale : color);
	} else {
		// Slow waves go through what fills it.
		float wave = noise(floor(vec2(spot.x + spot.z * 0.7, spot.y - time * 0.12) * 14.0) / 14.0 * vec2(1.6, 3.4) + time * 0.2);
		float body = fill.a * (0.75 + 0.5 * wave) * (1.0 + 2.2 * hot);
		// The other half of the pattern, so that front and back don't hide each other.
		if (!shows(FRAGCOORD.xy + (FRONT_FACING ? vec2(0.0) : vec2(2.0 * max(floor(VIEWPORT_SIZE.y / 420.0), 1.0), 0.0)), VIEWPORT_SIZE.y, body)) {
			discard;
		}
		ALBEDO = for_screen(mix(fill.rgb, wave > 0.62 ? vec3(1.0) : fill.rgb * 0.8, wave > 0.62 ? 0.35 : 0.5));
	}
}
