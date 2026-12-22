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
// How much dust lies on it. Every finger that has touched it shows in that.
uniform float dusted = 0.0;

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

// The marks of four fingers side by side, here and there. `on` is in metres.
float fingers(vec2 on) {
	vec2 at = (floor(on * 330.0) + 0.5) / 330.0 / vec2(0.074, 0.062);
	vec2 cell = floor(at);
	float mine = hash(cell + 3.0);
	if (mine < 0.45) {
		return 0.0;
	}
	at = fract(at) - 0.5 - (vec2(hash(cell + 7.0), hash(cell + 11.0)) - 0.5) * 0.18;
	at.y += at.x * (mine - 0.72) * 1.6;
	float n = clamp(floor(at.x * 4.6 + 2.0), 0.0, 3.0);
	vec2 off = (at - vec2((n - 1.5) / 4.6, 0.10 - 0.07 * (n - 1.6) * (n - 1.6))) / vec2(0.085, 0.17);
	float far = length(off);
	// The ridges of the skin.
	return far > 1.0 ? 0.0 : (fract(far * 2.6 + off.x * 0.3) < 0.62 ? 1.0 : 0.35);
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
	if (dusted > 0.0) {
		vec3 way = abs(out_from);
		vec2 on = way.y > max(way.x, way.z) ? spot.xz : (way.x > way.z ? spot.zy : spot.xy + 0.03);
		float grain = hash(floor(on * 150.0));
		float lies = out_from.y > 0.5 ? 0.75 : 0.16;
		float mark = fingers(on);
		if (mark > 0.0 && dusted > 0.4) {
			ALBEDO = mix(ALBEDO, vec3(0.60, 0.56, 0.47), mark * 0.9);
		} else if (grain < lies * dusted) {
			ALBEDO = mix(ALBEDO, vec3(0.47, 0.41, 0.31), 0.6);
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
