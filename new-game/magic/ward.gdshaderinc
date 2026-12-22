// Rings of light that run out from where something touched a barrier. In
// `touches`, xyz is the spot and w how many seconds ago it was.

uniform vec4 touches[4];
uniform vec4 force = vec4(0.0);

float rings(vec3 at, float speed, float lasts) {
	float light = 0.0;
	for (int n = 0; n < 4; n++) {
		float age = touches[n].w;
		if (force[n] > 0.0 && age < lasts) {
			float off = abs(distance(at, touches[n].xyz) - age * speed);
			light = max(light, (1.0 - smoothstep(0.0, 0.07 + age * 0.13, off)) * force[n] * (1.0 - age / lasts));
		}
	}
	return light;
}
