// Grey surface with a 1 m grid, so the distortion has lines to bend.
shader_type spatial;

uniform float base = 0.4;
uniform float line = 0.18;
varying vec3 world;
varying vec3 world_normal;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = abs(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = world_normal.y > 0.5 ? world.xz : (world_normal.x > 0.5 ? world.zy : world.xy);
	vec2 d = abs(fract(p - 0.5) - 0.5);
	vec2 w = fwidth(p);
	vec2 l = 1.0 - smoothstep(vec2(0.015), vec2(0.015) + w * 1.5, d);
	ALBEDO = vec3(mix(base, line, max(l.x, l.y)));
	ROUGHNESS = 1.0;
}
