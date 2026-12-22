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

varying vec3 spot;
// How many lines there are round it, and how many bits along each. A big one has more.
varying flat vec2 cells;

void vertex() {
	spot = VERTEX;
	float radius = length(MODEL_MATRIX[0].xyz);
	cells = vec2(floor(clamp(18.0 + radius * 20.0, 14.0, 96.0) / 4.0) * 4.0, clamp(8.0 + radius * 14.0, 9.0, 60.0));
}

void fragment() {
	float time = stepped(TIME, 12.0);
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
	if (!shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, light)) {
		discard;
	}
	float hue = noise(vec2(UV.x * 5.0, UV.y * 3.0 - time * 0.3));
	vec3 color = hue > 0.56 ? deep : tone;
	ALBEDO = for_screen(ring > 0.4 || rim > 0.9 || strand > 0.5 && hash(vec2(which, floor(bit) + 3.0)) > 0.8 ? pale : color);
}
