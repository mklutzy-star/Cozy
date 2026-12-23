// Shared by the parts of the beanstalk. Everything on it hangs on one line, the
// middle of the stalk, and appears as the tip grows past it.

uniform float up = 1.0;
// How tall it will be, which sets how fast it leans and how thick it is.
uniform float full = 7.0;
uniform vec2 lean = vec2(0.0);
// 1 while it stands, 0 once it lies: straight.
uniform float bend = 1.0;
uniform float wither = 0.0;
// Fire spreads both ways from a height. It hasn't started below 0.
uniform float burn_from = 0.0;
uniform float burn = -1.0;

// Beanstalk.middle() has to say the same.
vec3 middle(float high) {
	float share = high / full;
	vec2 aside = vec2(sin(high * 0.8), 1.0 - cos(high * 0.6)) * 0.13 * smoothstep(0.0, 2.0, high);
	aside = (aside + lean * share * share) * bend;
	return vec3(aside.x, high, aside.y);
}

// How far the fire has gone past this height: 0 at its edge, 1 once it is black.
float charred(float high) {
	return burn < 0.0 ? 0.0 : clamp((burn - abs(high - burn_from)) / 0.5, 0.0, 1.0);
}

vec3 aged(vec3 color, float black) {
	float light = dot(color, vec3(0.35, 0.5, 0.15));
	color = mix(color, vec3(0.80, 0.58, 0.32) * (light + 0.12), wither);
	return mix(color, vec3(0.07, 0.06, 0.06), smoothstep(0.15, 0.7, black));
}

vec3 embers(float black, vec2 at) {
	float edge = smoothstep(0.0, 0.25, black) * (1.0 - smoothstep(0.35, 1.0, black));
	return vec3(1.0, 0.42, 0.10) * edge * step(0.35, hash(floor(at * 9.0)));
}
