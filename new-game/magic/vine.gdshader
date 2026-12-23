shader_type spatial;
render_mode cull_back, specular_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/plants.gdshaderinc"
#include "res://magic/vine.gdshaderinc"
// The beanstalk's three twisted stems, and its roots. The mesh holds only which
// stem a point is on, how far along and how far round: UV2.x, UV.y and UV.x.
// UV2.y is 1 for a root.

// Only this much of it is there, from so far up to so far up, once it has burnt through.
uniform float part_from = 0.0;
uniform float part_to = 1000.0;
uniform float roots = 1.0;

varying float along;
varying float tone;
varying float high_up;

void vertex() {
	float turn = UV2.x * TAU / 3.0;
	vec3 at;
	vec3 next;
	float thick;
	if (UV2.y < 0.5) {
		float high = mix(part_from, min(up, part_to), UV.y);
		high_up = high;
		// Thinner higher up, and pinched to nothing at the tip.
		thick = mix(0.17, 0.085, high / full) * clamp((up - high) / 0.9 + 0.06, 0.0, 1.0) * mix(0.35, 1.0, clamp(up / 2.5, 0.0, 1.0));
		float wound = turn + high * 1.9;
		at = middle(high) + vec3(cos(wound), 0.0, sin(wound)) * thick * 1.08;
		next = middle(high + 0.06) + vec3(cos(wound + 0.114), 0.0, sin(wound + 0.114)) * thick * 1.08;
		along = high * 1.6;
	} else {
		float grown = clamp(up / 1.6, 0.0, 1.0);
		float far = UV.y * grown;
		float way = UV2.x * TAU / 6.0 + 0.5;
		vec2 to = vec2(cos(way + sin(far * 5.0 + UV2.x) * 0.22), sin(way + sin(far * 5.0 + UV2.x) * 0.22));
		at = vec3(to.x, 0.0, to.y) * (0.10 + far * 1.05);
		at.y = 0.34 * (1.0 - far) * (1.0 - far) * grown - 0.07 * far + 0.03 * sin(far * 11.0 + UV2.x * 2.0);
		next = at + vec3(to.x, -0.68 * (1.0 - far), to.y) * 0.1;
		thick = 0.115 * (1.0 - UV.y * 0.85) * grown * roots;
		high_up = 0.0;
		along = far * 2.2;
	}
	tone = UV2.y > 0.5 ? 2.0 : UV2.x;
	vec3 way_on = normalize(next - at);
	vec3 side = normalize(cross(way_on, vec3(0.31, 0.2, 0.93)));
	vec3 front = cross(way_on, side);
	NORMAL = side * VERTEX.x + front * VERTEX.z;
	VERTEX = at + NORMAL * thick;
}

void fragment() {
	vec3 color = plant(16.0, fract(vec2(UV.x * 2.0, along))).rgb;
	// One stem has the purple of the veins, and the roots are half earth.
	color = tone > 1.5 ? mix(color, vec3(0.42, 0.30, 0.20), UV2.y > 0.5 ? 0.75 : 0.0) : (tone > 0.5 ? mix(color, vec3(0.40, 0.22, 0.26), 0.35) : color);
	float black = charred(high_up);
	ALBEDO = for_screen(aged(color, black)) * 0.66;
	EMISSION = embers(black, vec2(UV.x * 2.0, along));
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(0.42, 1.0, smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION) / PI;
}
