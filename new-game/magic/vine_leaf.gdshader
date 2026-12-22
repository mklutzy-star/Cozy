shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/plants.gdshaderinc"
#include "res://magic/vine.gdshaderinc"
// Leaves, flowers, pods and tendrils on the beanstalk. In the mesh X goes across a
// leaf, Y along it and Z out of its face. UV2.x is its cell on the plant sheet.
// INSTANCE_CUSTOM: how high it sits, which way it points, its size, and a cell to
// use where the mesh has none.

// 1 for the big leaves at the top, which carry the detective and don't bend.
uniform float crown = 0.0;
uniform float open = 1.0;

varying flat float which;
varying flat float high_up;

void vertex() {
	vec3 facing;
	if (crown > 0.5) {
		which = UV2.x;
		high_up = up;
		VERTEX *= open * (1.0 - 0.55 * charred(up));
		// The tips tremble.
		float tip = smoothstep(0.5, 1.3, length(VERTEX.xz));
		VERTEX.y += tip * (0.03 * sin(TIME * 2.3 + VERTEX.x * 3.0) - wither * 0.35);
		facing = NORMAL;
	} else {
		float high = INSTANCE_CUSTOM.x;
		high_up = high;
		which = UV2.x < 0.0 ? INSTANCE_CUSTOM.w : UV2.x;
		float past = up - high - 0.25;
		// It unfolds once the tip has gone by, a little too far, and settles.
		float grown = past <= 0.0 ? 0.0 : 1.0 - exp(-past * 1.5) * cos(past * 3.2);
		grown *= INSTANCE_CUSTOM.z * (1.0 - 0.75 * charred(high)) * (1.0 - 0.3 * wither);
		vec2 to = vec2(cos(INSTANCE_CUSTOM.y), sin(INSTANCE_CUSTOM.y));
		float seed = fract(INSTANCE_CUSTOM.y * 3.7);
		float pitch = 0.25 + 0.4 * seed + 0.09 * sin(TIME * 1.8 + seed * 9.0 + high) - wither * 1.3 + (1.0 - clamp(past * 0.7, 0.0, 1.0)) * 0.9;
		vec3 out_way = vec3(to.x, 0.0, to.y);
		vec3 side = vec3(-to.y, 0.0, to.x);
		if (UV2.x < 0.0) {
			// Flowers stand up and out, and pods hang.
			pitch = which > 13.5 && which < 14.5 ? 1.57 : 0.95 + 0.06 * sin(TIME * 2.1 + seed * 7.0) - wither;
		}
		vec3 ahead = out_way * cos(pitch) + vec3(0.0, sin(pitch), 0.0);
		vec3 face = vec3(0.0, cos(pitch), 0.0) - out_way * sin(pitch);
		vec3 at = side * VERTEX.x + ahead * VERTEX.y + face * VERTEX.z;
		facing = side * NORMAL.x + ahead * NORMAL.y + face * NORMAL.z;
		VERTEX = middle(high) + out_way * mix(0.24, 0.12, high / full) + at * grown;
	}
	NORMAL = normalize(facing * 0.6 + vec3(0.0, 0.7, 0.0));
}

void fragment() {
	vec4 leaf = plant(which, UV);
	if (leaf.a < 0.5) {
		discard;
	}
	float black = charred(high_up);
	// Paler where the light comes through from behind.
	vec3 color = leaf.rgb * (FRONT_FACING ? 1.0 : 0.82);
	ALBEDO = for_screen(aged(color * vec3(0.97, 0.94, 0.92), black)) * 0.64;
	EMISSION = embers(black, UV * 3.0 + high_up);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.5, 1.0, smoothstep(-0.05, 0.15, dot(NORMAL, LIGHT)) * ATTENUATION) / PI;
}
