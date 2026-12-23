// The picture behind a field, bent. Shared by field.gdshader and barrier.gdshader.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depths : hint_depth_texture, repeat_disable, filter_nearest;

// `far` is how far the field is from the camera. What stands in front of it is left out, or it would smear into it.
vec3 bent(vec2 uv, vec2 offset, float far, mat4 inv_projection) {
	vec4 there = inv_projection * vec4(vec3(uv + offset, textureLod(depths, uv + offset, 0.0).r) * 2.0 - 1.0, 1.0);
	float away = -there.z / there.w;
	return textureLod(screen, away > 0.5 && away < far ? uv : uv + offset, 0.0).rgb;
}
