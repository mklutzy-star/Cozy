// Turns doors and casements on their hinges. UV2.x says which one a corner
// belongs to, counting from 1. Zero stays still.
// hinges: where each hinge stands (x, z), then the sine and cosine of its turn.

uniform sampler2D picture : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 hinges[96];

vec3 turned(vec3 point, vec2 about, vec2 turn) {
	vec2 from = point.xz - about;
	return vec3(from.x * turn.y + from.y * turn.x + about.x, point.y, from.y * turn.y - from.x * turn.x + about.y);
}
