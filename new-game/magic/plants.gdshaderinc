// The painted sheet of plants, eight cells to a row. Those in the first and the fourth row
// are twice as tall as they are wide, and the rest are square: see Growth.shape_of.

uniform sampler2D plants : filter_nearest, repeat_disable;

// Where each row begins, as a share of the sheet.
const float ROWS[6] = float[6](0.0, 0.25, 0.375, 0.5, 0.75, 0.875);

vec4 plant(float which, vec2 uv) {
	which = floor(which + 0.5);
	int row = int(which / 8.0);
	vec2 cell = vec2(0.125, row == 0 || row == 3 ? 0.25 : 0.125);
	vec2 corner = vec2((which - float(row) * 8.0) * 0.125, ROWS[row]);
	return texture(plants, corner + clamp(uv, 0.005, 0.995) * cell);
}
