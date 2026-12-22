shader_type spatial;
render_mode cull_disabled, specular_disabled;
// The detective's two-tone shading, with small, unsmoothed textures like a
// PlayStation game's. UV2.x picks the surface: 0 plain, 1 wood, 2 clay, 3 metal.

uniform sampler2D surfaces : filter_nearest, repeat_disable;
uniform float shadow_depth = 0.6;
uniform float brightness = 0.76;
// How brightly the lantern's panes shine.
uniform float glow = 0.0;
// How far a plant has grown above the rim of its pot.
uniform float sprout = 1.0;
uniform float sprout_from = 1000.0;

// Red-hot metal, and wood or paper darkened by water.
uniform float heat = 0.0;
uniform float damp = 0.0;
// White frost that has settled on it.
uniform float frost = 0.0;
// Above 0 once Wake has given it a life of its own.
uniform float awake = 0.0;

varying vec3 tint;

void vertex() {
	if (VERTEX.y > sprout_from) {
		vec3 root = vec3(0.0, sprout_from - 0.02, 0.0);
		VERTEX = root + (VERTEX - root) * sprout;
	}
	tint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		tint = pow(tint, vec3(2.2));
	}
}

void fragment() {
	vec2 at = vec2((floor(UV2.x + 0.5) + clamp(fract(UV.x), 0.01, 0.99)) / 4.0, fract(UV.y));
	ALBEDO = tint * texture(surfaces, at).r * brightness * 1.12 * (1.0 - 0.35 * damp);
	float rime = fract(sin(dot(floor(UV * 14.0), vec2(12.9898, 78.233))) * 43758.5453);
	ALBEDO = mix(ALBEDO, vec3(0.80, 0.92, 0.98) * brightness, step(rime + 0.001, frost * 0.4) * 0.8);
	ROUGHNESS = 1.0;
	EMISSION = tint * vec3(1.0, 0.6, 0.2) * glow * UV2.y + vec3(1.0, 0.32, 0.08) * heat;
	// Pale light along its edges, that breathes.
	EMISSION += vec3(0.10, 0.20, 0.42) * awake * (0.35 + 0.15 * sin(TIME * 4.0)) * step(0.55, 1.0 - abs(dot(NORMAL, VIEW)));
}

void light() {
	float lit = smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(1.0 - shadow_depth, 1.0, lit) / PI;
}
