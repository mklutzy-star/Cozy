// The paint of the island's ground. ground.gdshader is this, and ground_open.gdshader is this
// with holes in it. A picture with holes costs a tablet more, so only the pieces of ground
// that have one are drawn with that.
uniform sampler2D mask : filter_linear_mipmap, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D paving : filter_linear_mipmap, repeat_disable;
uniform vec2 land_origin = vec2(-256.0);
uniform vec2 land_size = vec2(1024.0, 512.0);
uniform vec3 cobble : source_color = vec3(0.50, 0.46, 0.39);

uniform vec3 grass_low : source_color = vec3(0.23, 0.28, 0.16);
uniform vec3 grass_dry : source_color = vec3(0.36, 0.35, 0.23);
uniform vec3 heather : source_color = vec3(0.29, 0.23, 0.25);
uniform vec3 earth : source_color = vec3(0.31, 0.27, 0.22);
uniform vec3 sand : source_color = vec3(0.48, 0.45, 0.38);
uniform vec3 rock_dark : source_color = vec3(0.17, 0.18, 0.19);
uniform vec3 rock_light : source_color = vec3(0.43, 0.42, 0.39);

// Ground raised by a spell carries its paint up with it: its UV says which
// patch of ground to copy, in metres from its middle.
uniform bool raised = false;
// Sunlight broken up by the waves overhead, while the camera is under water.
uniform float caustics = 0.0;

#ifdef OPEN
#include "res://island/holes.gdshaderinc"
#endif

varying vec2 patch;
varying vec3 world;
varying vec3 world_normal;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = raised ? vec3(0.0, 1.0, 0.0) : NORMAL;
	patch = raised ? MODEL_MATRIX[3].xz + UV : world.xz;
}

void fragment() {
#ifdef OPEN
	if (hole_at(world.xz) < 1.0) {
		discard;
	}
#endif
	vec4 m = texture(mask, (patch - land_origin) / land_size);
	vec4 near = texture(detail, patch * 0.31);
	vec4 far = texture(detail, patch * 0.021);

	vec3 color = mix(grass_low, grass_dry, smoothstep(0.3, 0.7, far.a * 0.75 + near.r * 0.25));
	color *= 0.8 + near.r * 0.4;
	color = mix(color, heather * (0.65 + near.r * 0.7), smoothstep(0.3, 0.7, m.a + near.r * 0.4 - 0.2));
	color = mix(color, sand * (0.86 + near.b * 0.1 + near.r * 0.1), smoothstep(0.3, 0.7, m.b + near.r * 0.4 - 0.2));
	color = mix(color, earth * (0.7 + near.r * 0.6), smoothstep(0.25, 0.75, m.r + near.r * 0.4 - 0.2));

	// Cliffs are painted from the side, stretched into upright columns.
	vec2 facing = abs(world_normal.xz);
	vec2 side_uv = facing.x > facing.y ? world.zy : world.xy;
	float columns = texture(detail, side_uv * vec2(0.16, 0.035)).g;
	float slabs = texture(detail, patch * 0.11).g;
	float stone = mix(slabs, columns, smoothstep(0.35, 0.7, 1.0 - world_normal.y + 0.2));
	vec3 rock = mix(rock_dark, rock_light, smoothstep(0.1, 0.75, stone * 0.75 + far.a * 0.35));
	color = mix(color, rock, smoothstep(0.3, 0.7, m.g + near.a * 0.4 - 0.2));

	float paved = texture(paving, (patch - land_origin) / land_size).r;
	float stones = texture(detail, patch * 0.55).g;
	color = mix(color, cobble * (0.72 + stones * 0.45), smoothstep(0.35, 0.65, paved));

	// Wet, darker ground at the waterline.
	color *= mix(0.62, 1.0, raised ? 1.0 : smoothstep(-0.1, 0.55, world.y));
	if (caustics > 0.0) {
		vec2 at = (floor(world.xz * 30.0) + 0.5) / 30.0;
		at += sin(at.yx * 2.3 + TIME * vec2(0.7, 0.9)) * 0.22;
		vec2 other = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * at * 1.37;
		float net = max(1.0 - abs(sin(at.x * 3.1 + sin(at.y * 2.3 + TIME))), 1.0 - abs(sin(other.y * 2.7 - sin(other.x * 2.9 - TIME * 0.8))));
		color *= 1.0 + caustics * (net > 0.93 ? 1.1 : (net > 0.8 ? 0.4 : 0.0));
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
}
