// Turns doors and casements on their hinges. UV2.x says which one a corner
// belongs to, counting from 1. Zero stays still.
// hinges: where each hinge stands (x, z), then the sine and cosine of its turn.

uniform sampler2D picture : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 hinges[96];
// How each one moves. w is 0 for an upright hinge. 1 slides it by xyz.
// 2 tilts it on a level hinge that runs along x and z, at height y.
uniform vec4 ways[96];

vec3 turned(vec3 point, vec2 about, vec2 turn) {
	vec2 from = point.xz - about;
	return vec3(from.x * turn.y + from.y * turn.x + about.x, point.y, from.y * turn.y - from.x * turn.x + about.y);
}

vec3 tilted(vec3 from, vec2 along, vec2 turn) {
	vec3 axis = vec3(along.x, 0.0, along.y);
	return from * turn.y + cross(axis, from) * turn.x + axis * dot(axis, from) * (1.0 - turn.y);
}

vec3 moved(vec3 point, int which) {
	vec4 hinge = hinges[which];
	vec4 way = ways[which];
	if (way.w > 1.5) {
		vec3 about = vec3(hinge.x, way.y, hinge.y);
		return about + tilted(point - about, way.xz, hinge.zw);
	}
	return way.w > 0.5 ? point + way.xyz : turned(point, hinge.xy, hinge.zw);
}

vec3 faced(vec3 normal, int which) {
	vec4 way = ways[which];
	if (way.w > 1.5) {
		return tilted(normal, way.xz, hinges[which].zw);
	}
	return way.w > 0.5 ? normal : turned(normal, vec2(0.0), hinges[which].zw);
}
