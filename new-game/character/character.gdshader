shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://magic/fx.gdshaderinc"
// Soft light with violet shadows and a coloured edge, over small unsmoothed textures.

uniform sampler2D albedo : source_color, filter_nearest, repeat_disable;
uniform float brightness = 0.8;
uniform float glow = 0.0;
uniform vec3 shadow_tint : source_color = vec3(0.45, 0.33, 0.62);
uniform vec3 rim_tint : source_color = vec3(1.0, 0.62, 0.42);
uniform float rim = 0.35;

// For the detective's coat only: `stride` pulls its hem after whichever leg is
// forward, and `flap` lifts it. Below `hem_start` it swings.
uniform float stride = 0.0;
uniform float flap = 0.0;
uniform float hem_start = -10.0;
// How much of it can't be seen, from 0 to 1.
instance uniform float faded = 0.0;

void vertex() {
	float hang = max(hem_start - VERTEX.y, 0.0);
	VERTEX.z -= clamp(VERTEX.x * 9.0, -1.0, 1.0) * stride * hang;
	VERTEX.z += flap * hang * (0.8 + 0.2 * sin(TIME * 9.0 + VERTEX.x * 12.0));
}

void fragment() {
	if (faded > 0.0 && !shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, 1.0 - faded)) {
		discard;
	}
	// Vertex colours in a glTF are linear, but this renderer works in sRGB.
	vec3 tint = OUTPUT_IS_SRGB ? pow(COLOR.rgb, vec3(1.0 / 2.2)) : COLOR.rgb;
	vec3 color = tint * texture(albedo, UV).rgb;
	ALBEDO = color * brightness;
	ROUGHNESS = 1.0;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = color * shadow_tint * 0.10 + color * rim_tint * edge * rim + texture(albedo, UV).rgb * glow;
}

// How dark the shadows of other things fall on this. Lower for a face, so that
// a hat brim doesn't hide the eyes.
uniform float shaded = 1.0;

void light() {
	float shadow = LIGHT_IS_DIRECTIONAL ? mix(1.0, ATTENUATION, shaded) : ATTENUATION;
	float facing = dot(NORMAL, LIGHT);
	float lit = smoothstep(-0.25, 0.75, facing) * mix(0.35, 1.0, shadow);
	DIFFUSE_LIGHT += LIGHT_COLOR * shadow * mix(shadow_tint * 0.45, vec3(1.0), lit) / PI;
}
