shader_type spatial;
render_mode world_vertex_coords, specular_disabled;
#include "res://magic/fx.gdshaderinc"
// Plates of ice on open water. Every plate starts as the same six-sided slab.
// Its corners are moved by an amount that depends only on where they are, so
// plates side by side always fit together. It grows out from its middle, cracks,
// and breaks up when it melts. INSTANCE_CUSTOM: when it froze, when it melts.

uniform float now = 0.0;
varying float rim;
varying vec3 world;
varying float melting;

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	float born = INSTANCE_CUSTOM.x;
	float melts = INSTANCE_CUSTOM.y;
	rim = UV.x;
	if (rim > 0.5) {
		vec2 corner = floor(VERTEX.xz * 3.0 + 0.5);
		VERTEX.xz += (vec2(hash(corner), hash(corner + 31.0)) - 0.5) * 0.36;
	}
	float grown = clamp((now - born) / 0.4, 0.0, 1.0);
	grown = 1.0 - pow(1.0 - grown, 3.0);
	float gone = clamp((now - melts) / 1.5, 0.0, 1.0);
	melting = clamp((now - melts + 1.8) / 1.8, 0.0, 1.0);
	float tilt = hash(floor(middle.xz * 5.0)) - 0.5;
	VERTEX.xz = mix(middle.xz, VERTEX.xz, grown * (1.0 - 0.8 * gone * gone) * 0.99);
	VERTEX.y += tilt * 0.02 - (1.0 - grown) * 0.06;
	// Broken loose, each piece rocks and goes under.
	VERTEX.y += (VERTEX.x - middle.x) * tilt * 0.5 * gone - gone * gone * 0.16 + sin(now * 2.0 + tilt * 40.0) * 0.012 * melting;
	world = VERTEX;
}

void fragment() {
	vec2 at = (floor(world.xz * 24.0) + 0.5) / 24.0;
	float cloud = noise(at * 1.4) * 0.6 + noise(at * 5.0) * 0.4;
	float vein = abs(noise(at * 2.3 + 7.0) - 0.5);
	vec3 color = cloud > 0.6 ? vec3(0.80, 0.90, 0.95) : (cloud > 0.4 ? vec3(0.66, 0.81, 0.90) : vec3(0.52, 0.71, 0.84));
	if (vein < 0.016 || rim > 0.95) {
		color = vec3(0.93, 0.98, 1.0);
	}
	// Dark cracks open before it goes.
	float crack = abs(noise(at * 3.1 + 19.0) - 0.5);
	if (crack < 0.05 * melting - 0.004 || (rim > 0.95 && melting > 0.3)) {
		color = vec3(0.16, 0.32, 0.43);
	}
	ALBEDO = for_screen(color * 0.56);
	ROUGHNESS = 1.0;
}

// The same two tones as the detective and the things they carry.
void light() {
	float lit = smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.5, 1.0, lit) / PI;
}
