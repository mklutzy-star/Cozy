shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://magic/fx.gdshaderinc"
#include "res://magic/look/stars.gdshaderinc"
// A hole in space: stars that lie far behind it, or what there is to see at the other end,
// inside a rim of broken lines of force. The mesh is flat, and measured as `sides` is, from
// its middle.

uniform vec3 pale = vec3(0.90, 1.0, 1.0);
uniform vec3 tone = vec3(0.40, 0.94, 0.92);
uniform vec3 deep = vec3(0.56, 0.42, 0.98);
// From its middle to its sides, and how round its corners are. Alike, it is a circle.
uniform vec2 sides = vec2(1.07);
uniform float bend = 1.07;
// How far its lines reach out over the edge, and how many big pixels there are in one unit.
uniform float lip = 0.17;
uniform float fine = 19.0;
// How far it is open.
uniform float grown = 1.0;
// How much of it is left out, where it would hide the detective.
uniform float thin = 0.0;
// Something goes through it: where, and how long ago as a share of a second.
uniform vec3 ripple = vec3(0.0, 0.0, 1.0);
// What there is to see at the other end, and how wide that looks, in radians from its
// middle to its side.
uniform sampler2D view : filter_nearest, repeat_disable, hint_default_black;
uniform float sees = 0.0;
uniform float wide = 0.7;
// Nobody else can see that it is there.
uniform float secret = 0.0;

varying vec2 at;
varying vec3 across;
varying vec3 upward;

// How far it is to the edge, less than 0 inside.
float edge(vec2 spot) {
	vec2 off = abs(spot) - (sides - bend);
	return length(max(off, 0.0)) + min(max(off.x, off.y), 0.0) - bend;
}

void vertex() {
	at = VERTEX.xy;
	across = normalize((MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	upward = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	float time = stepped(TIME, 12.0);
	float open = max(grown, 0.001);
	float off = edge(at / open) * open;
	float round_it = atan(at.y, at.x) / TAU + 0.5;
	vec3 color;
	float body = 1.0 - thin;
	// A ring runs out over it from where something went through.
	float run = abs(distance(at, ripple.xy) - ripple.z * 2.2 * bend);
	float ring = ripple.z < 1.0 ? (1.0 - smoothstep(0.0, 0.12 * bend + 0.02, run)) * (1.0 - ripple.z) : 0.0;
	if (off < 0.0) {
		// Everything crowds together towards its edge, as in a ball of glass.
		float far = clamp(1.0 + off / (bend * open), 0.0, 1.0);
		vec3 out_to = normalize(-VIEW);
		vec2 slide = vec2(dot(out_to, across), dot(out_to, upward));
		float swirl = far * far * 0.5 - time * 0.03;
		vec2 turned = mat2(vec2(cos(swirl), sin(swirl)), vec2(-sin(swirl), cos(swirl))) * at;
		color = stars(turned / bend * (1.0 + 0.7 * far * far * far), slide, fine * bend, time);
		if (sees > 0.0) {
			vec2 look = at / max(sides.x, sides.y) + normalize(at - ripple.xy + 0.0001) * ring * 0.08;
			float out_by = length(look);
			vec2 uv = look * (tan(min(out_by, 1.0) * wide) / (tan(wide) * max(out_by, 0.001)));
			vec3 there = texture(view, vec2(uv.x, -uv.y) * 0.5 + 0.5).rgb;
			float rim = smoothstep(0.84, 1.0, far + 0.05 * hash(vec2(floor(round_it * 60.0), floor(time * 4.0))));
			color = mix(color, there, sees * step(rim, 0.5));
		}
		color = mix(color, tone, step(0.45, ring) * 0.8);
		if (off > -lip * 0.35) {
			color = mix(deep, tone, step(0.5, hash(vec2(floor(round_it * 34.0 - time), 5.0))));
			body = max(body, 0.7);
		}
	} else {
		float strand = floor((round_it + time * 0.012) * 46.0);
		float reach = lip * (0.35 + 0.65 * hash(vec2(strand, floor(time * 5.0))) + 0.6 * ring);
		if (off > reach) {
			discard;
		}
		color = off < lip * 0.3 ? pale : (hash(vec2(strand, 3.0)) > 0.45 ? tone : deep);
		body = 1.0 - secret * 0.7;
	}
	color = mix(color, color * vec3(0.36, 0.26, 0.55), secret);
	if (!shows(FRAGCOORD.xy, VIEWPORT_SIZE.y, body)) {
		discard;
	}
	ALBEDO = for_screen(color);
}
