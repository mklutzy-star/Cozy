shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "res://magic/fx.gdshaderinc"
// Seven colours in an arc between two places. The strip always turns its face to the
// camera, with red on the outside, so that it is an arc from wherever it is seen.
// UV.x runs from one end to the other, and UV.y from the inside out.

uniform vec3 begins = vec3(0.0);
uniform vec3 ends = vec3(10.0, 0.0, 0.0);
uniform float high = 4.0;
uniform float wide = 0.6;
// How far it has come across, and how much of it is left, from 0 to 1.
uniform float grown = 1.0;
uniform float clear = 1.0;

const vec3 BANDS[7] = vec3[7](vec3(0.60, 0.34, 0.86), vec3(0.32, 0.38, 0.92), vec3(0.24, 0.66, 0.96), vec3(0.36, 0.84, 0.42), vec3(0.98, 0.92, 0.36), vec3(1.0, 0.64, 0.24), vec3(0.96, 0.30, 0.28));

void vertex() {
	float turn = UV.x * PI;
	vec3 spot = mix(begins, ends, 0.5 - 0.5 * cos(turn)) + vec3(0.0, high * sin(turn), 0.0);
	vec3 along = normalize((ends - begins) * 0.5 * sin(turn) + vec3(0.0, high * cos(turn), 0.0) + vec3(0.0001));
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - spot);
	vec3 side = cross(along, to_eye);
	side = length(side) < 0.05 ? vec3(0.0, 1.0, 0.0) : normalize(side);
	// Out is away from what lies under the arc.
	vec3 across = normalize(cross(ends - begins, vec3(0.0, 1.0, 0.0)) + vec3(0.0001));
	side *= dot(across, to_eye) < 0.0 ? 1.0 : -1.0;
	spot += side * (UV.y - 0.5) * wide;
	VERTEX = (VIEW_MATRIX * vec4(spot, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float time = stepped(TIME, 10.0);
	float along = UV.x * (length(ends - begins) + high) / wide;
	vec2 cell = floor(vec2(along * 9.0, UV.y * 21.0));
	// The edges of the bands are a little ragged, and drops in it glint.
	float place = clamp(UV.y * 7.0 + (hash(cell) - 0.5) * 0.5, 0.0, 6.99);
	vec3 color = BANDS[int(place)];
	float glint = step(0.985, hash(cell + floor(time * 3.0)));
	color = mix(color, vec3(1.0), glint * 0.8);
	float head = smoothstep(grown, grown - 0.05, UV.x);
	float feet = smoothstep(0.0, 0.05, UV.x) * smoothstep(1.0, 0.97, UV.x);
	float rims = smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.9, UV.y);
	float much = head * (0.35 + 0.65 * feet) * rims * clear;
	if (grown >= 1.0) {
		much = (0.35 + 0.65 * feet) * rims * clear;
	}
	if (much < 0.03) {
		discard;
	}
	ALBEDO = for_screen(color);
	ALPHA = floor(much * 6.0 + 0.5) / 6.0 * 0.62;
}
