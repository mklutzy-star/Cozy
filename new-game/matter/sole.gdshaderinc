// The sole of a boot, wider across the ball of the foot, and a heel behind a gap. It is 0 in
// the middle of either of them, 1 at the edge, and more than that beside them. `off` is the
// way out from the middle. `left` is 1 for a left foot. `uv` runs from 0 to 1, from the toes
// to the heel.
float sole(vec2 uv, float left, out vec2 off) {
	vec2 at = chunky(uv, vec2(9.0, 18.0)) - 0.5;
	at.x *= left > 0.5 ? -1.0 : 1.0;
	vec2 in_sole = (at - vec2(0.03, -0.16)) / vec2(0.44, 0.37);
	vec2 in_heel = (at - vec2(-0.03, 0.34)) / vec2(0.34, 0.18);
	off = length(in_sole) < length(in_heel) ? in_sole : in_heel;
	float out_to = length(off);
	off.x *= left > 0.5 ? -1.0 : 1.0;
	return out_to;
}

// The nails in it, 1 where there is one.
float nails(vec2 uv) {
	vec2 nail = abs(fract((chunky(uv, vec2(9.0, 18.0)) - 0.5) * vec2(3.0, 6.0)) - 0.5);
	return max(nail.x, nail.y) < 0.17 ? 1.0 : 0.0;
}
