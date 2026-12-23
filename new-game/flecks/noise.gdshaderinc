// Numbers that look like chance. fx.gdshaderinc has them for things in the world, and
// what is drawn on the screen can use them too.
#ifndef NOISE_INC
#define NOISE_INC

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

// Time in steps, like an old game's animation.
float stepped(float seconds, float a_second) {
	return floor(seconds * a_second) / a_second;
}

#endif
