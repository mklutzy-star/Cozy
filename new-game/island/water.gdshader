shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform sampler2D ground_height : filter_linear, repeat_disable;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform vec2 land_origin = vec2(-256.0);
uniform vec2 land_size = vec2(1024.0, 512.0);
uniform float still = 0.0;
uniform vec3 shallow : source_color = vec3(0.27, 0.36, 0.34);
uniform vec3 deep : source_color = vec3(0.08, 0.14, 0.17);
// A ball of air that the water stays out of: its middle, and how wide it is.
uniform vec4 dry = vec4(0.0);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float stepped_time() {
	return floor(TIME * 8.0) / 8.0;
}

void fragment() {
	float from_dry = dry.w > 0.0 ? distance(world, dry.xyz) - dry.w : 100.0;
	if (from_dry < 0.0) {
		discard;
	}
	// Water depth comes from the saved ground heights, which is much cheaper on a
	// tablet than reading the screen's depth.
	vec2 uv = (world.xz - land_origin) / land_size;
	float ground = texture(ground_height, uv).r;
	float outside = smoothstep(0.475, 0.498, max(abs(uv.x - 0.5), abs(uv.y - 0.5)));
	float depth = mix(world.y - ground, 12.0, outside);

	vec2 a = texture(ripples, world.xz * 0.045 + TIME * vec2(0.012, 0.007)).xy - 0.5;
	vec2 b = texture(ripples, world.xz * 0.013 - TIME * vec2(0.004, 0.006)).xy - 0.5;
	vec2 slope = (a + b) * mix(0.55, 0.15, still);
	NORMAL = normalize((VIEW_MATRIX * vec4(slope.x, 1.0, slope.y, 0.0)).xyz);

	float wave = sin(depth * 5.0 + TIME * 0.9 + a.x * 9.0) * 0.5 + 0.5;
	float foam = (1.0 - smoothstep(0.03, 0.5, depth)) * smoothstep(0.45, 0.75, wave + a.y) * (1.0 - still);
	if (from_dry < 1.2) {
		// Broken foam where it laps against the air, and ripples running out.
		vec2 bit = (floor(world.xz * 24.0) + 0.5) / 24.0;
		float rough = texture(ripples, bit * 0.55 + stepped_time() * 0.05).x;
		float ripple = abs(fract(from_dry * 2.4 - TIME * 0.7) - 0.5) * 2.0;
		foam = max(foam, step(from_dry, 0.02 + rough * 0.17));
		foam = max(foam, step(0.86, ripple) * step(0.47, rough) * (1.0 - from_dry / 1.2) * 0.8);
	}
	ALBEDO = mix(mix(shallow, deep, smoothstep(0.2, 4.5, depth)), vec3(0.82, 0.84, 0.80), foam);
	ALPHA = clamp(smoothstep(-0.02, 2.6, depth) * 0.72 + 0.24 + foam * 0.5, 0.0, 0.97) * smoothstep(-0.02, 0.08, depth);
	if (dry.w > 0.0) {
		// Clear enough to see the air and whoever is in it, further down.
		vec3 eye_way = world - CAMERA_POSITION_WORLD;
		vec3 to_dry = dry.xyz - CAMERA_POSITION_WORLD;
		float behind = dot(to_dry, normalize(eye_way)) - length(eye_way);
		float aside = length(cross(to_dry, normalize(eye_way)));
		ALPHA *= behind > 0.0 ? 1.0 - 0.62 * (1.0 - smoothstep(dry.w * 0.9, dry.w * 1.5, aside)) : 1.0;
	}
	ROUGHNESS = 0.18;
	SPECULAR = 0.45;
}
