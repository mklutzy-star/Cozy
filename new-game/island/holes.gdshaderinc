// The holes that spells have left in the ground: x and z of the middle, and how wide.
uniform vec3 holes[8];
uniform int hole_count = 0;

// How far off the nearest hole is, as a share of how wide that is. Under 1 is inside it.
float hole_at(vec2 at) {
	float nearest = 1000.0;
	for (int n = 0; n < hole_count; n++) {
		nearest = min(nearest, distance(at, holes[n].xy) / max(holes[n].z, 0.01));
	}
	return nearest;
}
