// The painted sheet of plants. Its first eight cells are tall, and the rest are
// square, eight to a row.

uniform sampler2D plants : filter_nearest, repeat_disable;

vec4 plant(float which, vec2 uv) {
	which = floor(which + 0.5);
	float row = floor(which / 8.0);
	vec2 cell = row < 0.5 ? vec2(0.125, 0.5) : vec2(0.125, 0.25);
	vec2 corner = vec2((which - row * 8.0) * 0.125, row < 0.5 ? 0.0 : 0.25 + row * 0.25);
	return texture(plants, corner + clamp(uv, 0.005, 0.995) * cell);
}
