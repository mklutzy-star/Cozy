#include "res://magic/noise.gdshaderinc"
// What there is in a hole in space: stars, over slow clouds of dust.

// The near ones slide past the far ones as `slide` moves. `fine` is how many big pixels
// there are across one unit.
vec3 stars(vec2 at, vec2 slide, float fine, float time) {
	vec2 pixel = (floor(at * fine) + 0.5) / fine;
	float dust = noise(pixel * 1.9 + slide * 1.2 + time * 0.05) * 0.65 + noise(pixel * 5.0 - slide - time * 0.03) * 0.35;
	dust = floor(dust * 7.0) / 7.0;
	vec3 color = mix(vec3(0.02, 0.02, 0.07), vec3(0.17, 0.09, 0.36), smoothstep(0.3, 0.85, dust));
	color += vec3(0.0, 0.10, 0.12) * smoothstep(0.62, 0.8, noise(pixel * 2.6 + slide * 1.5 + 7.0));
	for (int n = 1; n < 4; n++) {
		float layer = float(n);
		vec2 cell = floor((at + slide * layer * 0.45) * fine / (n == 3 ? 2.0 : 1.0));
		float star = hash(cell + layer * 17.0);
		if (star > 0.985) {
			float shine = fract(star * 971.0 + time * (0.2 + fract(star * 331.0) * 0.5));
			color = shine > 0.25 ? (fract(star * 577.0) > 0.4 ? vec3(0.92, 1.0, 1.0) : vec3(1.0, 0.92, 0.74)) * (n == 1 ? 0.6 : 1.0) : vec3(0.36, 0.72, 0.84) * 0.7;
		}
	}
	return color;
}
