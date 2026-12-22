shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://magic/fx.gdshaderinc"
// The detective's two-tone shading, with small, unsmoothed textures like a
// PlayStation game's. UV2.x picks the surface: 0 plain, 1 wood, 2 clay, 3 metal.

uniform sampler2D surfaces : filter_nearest, repeat_disable;
// Things out of a furnished room bring a picture of their own, and stay lit like
// the furniture they came from.
uniform sampler2D paint : source_color, filter_nearest;
uniform bool painted = false;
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
// How much of the frost on it is left, and which way the nearest fire is. The
// longer that is, the warmer, up to 1.
uniform float frost = 0.0;
uniform vec3 fire_near = vec3(0.0);
// Wet from frost that has melted.
uniform float wet = 0.0;
// Above 0 once Wake has given it a life of its own.
uniform float awake = 0.0;

varying vec3 tint;
varying vec3 spot;
varying vec3 out_from;

void vertex() {
	spot = VERTEX;
	out_from = NORMAL;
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
	ALBEDO = tint * (painted ? texture(paint, UV).rgb : texture(surfaces, at).rrr * brightness * 1.12) * (1.0 - 0.35 * damp);
	ALBEDO *= 1.0 - 0.3 * wet;
	if (frost > 0.0) {
		// It shrinks in patches. What lies on top stays longest, and what faces a
		// fire goes first.
		vec3 cell = (floor(spot * 90.0) + 0.5) / 90.0;
		vec3 way = abs(out_from);
		vec2 flat_at = way.y > max(way.x, way.z) ? cell.xz : (way.x > way.z ? cell.zy + 5.0 : cell.xy + 9.0);
		float lumps = noise(flat_at * 13.0) * 0.62 + noise(flat_at * 34.0) * 0.38;
		float thick = frost * 1.35 + 0.22 * out_from.y * frost - 0.12 - lumps - max(dot(out_from, fire_near), 0.0) * (1.1 - frost * 0.6);
		if (thick > 0.0) {
			float grain = hash(flat_at * 90.0);
			vec3 rime = thick < 0.07 ? vec3(0.20, 0.34, 0.47) : (thick + grain * 0.3 > 0.42 ? vec3(0.47, 0.53, 0.57) : vec3(0.35, 0.45, 0.54));
			// Here and there a crystal catches the light.
			if (grain > 0.985 && fract(TIME * 0.6 + grain * 70.0 + dot(VIEW, vec3(3.0))) > 0.7) {
				rime = vec3(1.1);
			}
			ALBEDO = mix(ALBEDO, rime, thick < 0.07 ? 0.65 : 0.92);
		} else {
			ALBEDO *= 0.72;
		}
	}
	ROUGHNESS = 1.0;
	EMISSION = tint * vec3(1.0, 0.6, 0.2) * glow * UV2.y + vec3(1.0, 0.32, 0.08) * heat;
	// Pale light along its edges, that breathes.
	EMISSION += vec3(0.10, 0.20, 0.42) * awake * (0.35 + 0.15 * sin(TIME * 4.0)) * step(0.55, 1.0 - abs(dot(NORMAL, VIEW)));
}

void light() {
	if (painted) {
		DIFFUSE_LIGHT += LIGHT_COLOR * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION / PI;
	} else {
		float lit = smoothstep(0.02, 0.1, dot(NORMAL, LIGHT)) * ATTENUATION;
		DIFFUSE_LIGHT += LIGHT_COLOR * 0.4 * mix(1.0 - shadow_depth, 1.0, lit) / PI;
	}
}
