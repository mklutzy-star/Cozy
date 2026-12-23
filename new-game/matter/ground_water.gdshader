shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://magic/fx.gdshaderinc"
// Water on the ground in flat bands of colour, with a pale rim. Where it is only
// a film, the stones look darker instead. UV2 is how much of it is ink, and how much soil.

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Metres of water, nudged into small steps so the edge isn't perfectly smooth.
	float speck = fract(sin(dot(floor(world.xz * 40.0), vec2(12.9898, 78.233))) * 43758.5453);
	float depth = UV.x * (0.95 + 0.1 * speck);
	// How steeply the water thins out here: only a real edge gets a rim.
	float slope = fwidth(UV.x) / (length(fwidth(world.xz)) + 0.00001);
	float ripple = sin(world.x * 11.0 + sin(world.z * 7.0 + TIME) * 1.6 + TIME * 1.7) * (0.6 + 0.4 * sin(world.z * 5.0 - TIME));
	vec3 color;
	float alpha;
	if (depth < 0.0003) {
		discard;
	} else if (depth < 0.0009) {
		color = vec3(0.10, 0.09, 0.08);
		alpha = 0.32;
	} else if (depth < 0.0015 && slope > 0.003) {
		color = vec3(0.85, 0.94, 0.99);
		alpha = 0.7;
	} else if (depth < 0.006) {
		color = ripple > 0.955 ? vec3(0.85, 0.94, 0.99) : vec3(0.50, 0.73, 0.88);
		alpha = mix(0.25, 0.55, smoothstep(0.0009, 0.003, depth));
	} else if (depth < 0.025) {
		color = ripple > 0.955 ? vec3(0.85, 0.94, 0.99) : vec3(0.33, 0.57, 0.77);
		alpha = 0.7;
	} else {
		color = vec3(0.23, 0.44, 0.66);
		alpha = 0.82;
	}
	// Ink: black, with a violet sheen that wanders.
	if (UV2.x > 0.04 && depth >= 0.0005) {
		float inky = smoothstep(0.03, 0.3, UV2.x);
		vec3 ink = ripple > 0.9 ? vec3(0.42, 0.38, 0.62) : (ripple > 0.62 ? vec3(0.14, 0.12, 0.24) : vec3(0.055, 0.05, 0.10));
		color = mix(color, ink, inky);
		alpha = mix(alpha, 0.94, inky);
	}
	// Mud: thick and dull, lit by the way it slopes, wet where it is thin. It ends in a lip.
	float lip = UV2.y > 0.3 ? 0.0032 + 0.0022 * noise(world.xz * 9.0) : 0.0;
	if (depth < lip) {
		discard;
	}
	float much = smoothstep(0.1, 0.4, UV2.y);
	if (UV2.y > 0.12 && depth >= 0.0005) {
		vec3 up = normalize(cross(dFdy(world), dFdx(world)));
		up = up.y < 0.0 ? -up : up;
		float lit = dot(up, normalize(vec3(0.55, 0.7, 0.35)));
		float clod = noise(floor(world.xz * 40.0) / 40.0 * 9.0);
		vec3 mud = mix(vec3(0.20, 0.14, 0.08), vec3(0.44, 0.33, 0.21), clamp(lit * 1.25 - 0.35 + 0.35 * clod, 0.0, 1.0));
		mud = lit > 0.93 && clod > 0.66 ? vec3(0.62, 0.52, 0.38) : mud;
		color = mix(color, depth < lip + 0.0016 ? mud * 0.55 : mud, much);
		alpha = mix(alpha, 1.0, much);
	}
	// Frozen: chalky, with veins, and still. It thaws in patches with a dark rim.
	vec2 at = (floor(world.xz * 30.0) + 0.5) / 30.0;
	float ice = UV.y * 1.12 - noise(at * 3.2) * 0.7 - noise(at * 9.0) * 0.3;
	if (ice > 0.0 && depth > 0.0004) {
		float vein = abs(sin(at.x * 9.0 + sin(at.y * 13.0) * 1.3) * cos(at.y * 7.0 - sin(at.x * 5.0)));
		if (much > 0.5) {
			// Frozen mud: pale and dull, with needles of ice in its hollows and along its cracks.
			float hollow = noise(at * 14.0) * 0.6 + noise(at * 31.0) * 0.4;
			vec3 clay = mix(color, vec3(0.50, 0.46, 0.42), 0.55);
			color = vein < 0.035 ? vec3(0.17, 0.14, 0.12) : (hollow < 0.36 ? vec3(0.86, 0.93, 0.97) : (hollow < 0.43 ? vec3(0.63, 0.67, 0.69) : clay));
			alpha = 1.0;
		} else {
			color = vein < 0.09 ? vec3(0.97, 0.995, 1.0) : (speck > 0.5 ? vec3(0.74, 0.87, 0.95) : vec3(0.68, 0.83, 0.92));
			if (ice < 0.05 && UV.y < 0.97) {
				color = vec3(0.45, 0.66, 0.80);
			}
			alpha = 0.93;
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
	ALPHA = alpha;
}
