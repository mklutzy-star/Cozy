shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform sampler2D ground_height : filter_linear, repeat_disable;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform vec2 land_origin = vec2(-256.0);
uniform vec2 land_size = vec2(1024.0, 512.0);
uniform float still = 0.0;
uniform vec3 shallow : source_color = vec3(0.27, 0.36, 0.34);
uniform vec3 deep : source_color = vec3(0.08, 0.14, 0.17);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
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
	ALBEDO = mix(mix(shallow, deep, smoothstep(0.2, 4.5, depth)), vec3(0.82, 0.84, 0.80), foam);
	ALPHA = clamp(smoothstep(-0.02, 2.6, depth) * 0.72 + 0.24 + foam * 0.5, 0.0, 0.97) * smoothstep(-0.02, 0.08, depth);
	ROUGHNESS = 0.18;
	SPECULAR = 0.45;
}
