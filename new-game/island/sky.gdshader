shader_type sky;

uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform vec3 high : source_color = vec3(0.36, 0.47, 0.56);
uniform vec3 horizon : source_color = vec3(0.76, 0.77, 0.73);
uniform vec3 cloud_light : source_color = vec3(0.90, 0.87, 0.80);
uniform vec3 cloud_dark : source_color = vec3(0.52, 0.55, 0.58);

void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 color = mix(horizon, high, pow(up, 0.55));
	vec2 uv = EYEDIR.xz / (up + 0.18);
	float a = texture(clouds, uv * 0.11).r;
	float b = texture(clouds, uv * 0.29 + 0.4).r;
	float cover = smoothstep(0.42, 0.66, a * 0.7 + b * 0.3) * smoothstep(0.02, 0.22, up);
	color = mix(color, mix(cloud_light, cloud_dark, smoothstep(0.35, 0.75, b)), cover * 0.8);
	float sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	color += vec3(1.0, 0.82, 0.56) * (pow(sun, 900.0) * 2.0 + pow(sun, 10.0) * 0.18) * (1.0 - cover * 0.6);
	COLOR = color;
}
