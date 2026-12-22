// Shared by the looks of spells. INSTANCE_CUSTOM.x is a number of its own for each
// piece, from 0 to 1.

// Turns a flat picture to face the camera, but keeps its long side where it points.
mat4 facing(mat4 view, mat4 back, mat4 model) {
	vec3 along = model[1].xyz;
	float tall = length(along);
	along /= max(tall, 0.0001);
	vec3 eye = back[3].xyz - model[3].xyz;
	vec3 side = normalize(cross(along, eye) + vec3(0.00001));
	return view * mat4(vec4(side * length(model[0].xyz), 0.0), vec4(along * tall, 0.0), vec4(normalize(cross(side, along)), 0.0), model[3]);
}

// And one that faces it whichever way it is seen from.
mat4 towards(mat4 view, mat4 model) {
	float wide = length(model[0].xyz);
	return mat4(vec4(wide, 0.0, 0.0, 0.0), vec4(0.0, wide, 0.0, 0.0), vec4(0.0, 0.0, wide, 0.0), view * model[3]);
}

// How many big pixels there are from the middle of a ball to its rim, for its radius in
// metres. It goes up in steps, so that they don't creep while a ball grows.
float grid(float radius) {
	return clamp(floor(exp2(floor(log2(max(radius, 0.01) * 64.0) * 2.0) * 0.5)), 12.0, 72.0);
}

float hash3(vec3 at) {
	at = fract(at * 0.3183099 + vec3(0.71, 0.113, 0.419)) * 17.0;
	return fract(at.x * at.y * at.z * (at.x + at.y + at.z));
}

// Smooth noise from 0 to 1 in a space, so that it has no seam on a ball.
float noise3(vec3 at) {
	vec3 cell = floor(at);
	vec3 in_cell = fract(at);
	in_cell = in_cell * in_cell * (3.0 - 2.0 * in_cell);
	vec2 low = mix(vec2(hash3(cell), hash3(cell + vec3(0.0, 0.0, 1.0))), vec2(hash3(cell + vec3(1.0, 0.0, 0.0)), hash3(cell + vec3(1.0, 0.0, 1.0))), in_cell.x);
	vec2 high = mix(vec2(hash3(cell + vec3(0.0, 1.0, 0.0)), hash3(cell + vec3(0.0, 1.0, 1.0))), vec2(hash3(cell + vec3(1.0, 1.0, 0.0)), hash3(cell + vec3(1.0))), in_cell.x);
	vec2 both = mix(low, high, in_cell.y);
	return mix(both.x, both.y, in_cell.z);
}
