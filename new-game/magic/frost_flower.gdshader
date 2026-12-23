shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// Ribbons of ice that curl: white at their edges, blue where they fold away, and brighter for
// a moment where the light runs over them. Each flower comes up as a bud and then opens.
// UV is across and along a ribbon, UV2 when the flower opens and a number of the ribbon's own,
// and CUSTOM0 where the flower stands.

uniform float now = 0.0;
uniform float melted = 0.0;

varying float up_to;
varying flat float own;

const vec3 ICE[5] = vec3[5](vec3(1.0, 1.0, 1.0), vec3(0.925, 0.984, 1.0), vec3(0.72, 0.91, 1.0), vec3(0.49, 0.79, 0.955), vec3(0.31, 0.61, 0.86));

void vertex() {
	float since = max(now - UV2.x - UV2.y * 0.16, 0.0);
	float up = 1.0 - exp(-since * 6.0) * cos(since * 7.0);
	float open = 1.0 - exp(-max(since - 0.12, 0.0) * 4.0) * cos(max(since - 0.12, 0.0) * 6.5);
	vec3 off = VERTEX - CUSTOM0.xyz;
	off.y *= up * (1.0 - 0.75 * melted);
	off.xz *= mix(0.16, 1.0, open) * min(up * 2.0, 1.0) * (1.0 - 0.45 * melted);
	VERTEX = CUSTOM0.xyz + off;
	up_to = UV.y;
	own = UV2.y;
}

void fragment() {
	vec2 at = chunky(UV, vec2(5.0, 16.0));
	float facing = abs(dot(NORMAL, VIEW));
	float edge = abs(at.x - 0.5) * 2.0;
	float grain = hash(floor(UV * vec2(5.0, 16.0)) + own * 31.0);
	int tone = int(floor(clamp((1.0 - facing) * 2.6 + (1.0 - at.y) * 1.3 + grain * 0.7 - edge * 1.4, 0.0, 4.0)));
	// A glint runs along it, now and then.
	float runs = fract(stepped(TIME, 8.0) * 0.23 + own * 5.3) * 3.0;
	if (abs(at.y - runs) < 0.07) {
		tone = 0;
	}
	if (hash(floor(UV * vec2(5.0, 16.0)) + 3.0) < melted * 1.2 - (1.0 - at.y) * 0.3) {
		discard;
	}
	ALBEDO = for_screen(ICE[tone]);
}
