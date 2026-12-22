// Shared by the spell effects. They are drawn in chunky pixels and a few flat
// colours, moving in small steps, to sit beside small unsmoothed textures.

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(12.9898, 78.233))) * 43758.5453);
}

// Smooth noise from 0 to 1.
float noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 in_cell = fract(at);
	in_cell = in_cell * in_cell * (3.0 - 2.0 * in_cell);
	float low = mix(hash(cell), hash(cell + vec2(1.0, 0.0)), in_cell.x);
	float high = mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), in_cell.x);
	return mix(low, high, in_cell.y);
}

// The middle of the big pixel this point is in.
vec2 chunky(vec2 at, vec2 across) {
	return (floor(at * across) + 0.5) / across;
}

// Time in steps, like an old game's animation.
float stepped(float seconds, float a_second) {
	return floor(seconds * a_second) / a_second;
}

// See-through by leaving pixels out in a pattern, as old consoles did. It needs
// no sorting. `screen` is FRAGCOORD.xy and `high` the height of the view.
bool shows(vec2 screen, float high, float alpha) {
	ivec2 at = ivec2(mod(floor(screen / max(floor(high / 420.0), 1.0)), 4.0));
	int pattern[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return alpha > (float(pattern[at.y * 4 + at.x]) + 0.5) / 16.0;
}

vec3 for_screen(vec3 color) {
	return OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
}

// Turns a flat picture to face the camera but stay upright.
mat4 upright(mat4 view, mat4 back, mat4 model) {
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), back[2].xyz));
	float wide = length(model[0].xyz);
	float tall = length(model[1].xyz);
	return view * mat4(vec4(side * wide, 0.0), vec4(0.0, tall, 0.0, 0.0), vec4(normalize(cross(side, vec3(0.0, 1.0, 0.0))), 0.0), model[3]);
}
