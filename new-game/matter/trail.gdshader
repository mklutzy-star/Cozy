shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://magic/fx.gdshaderinc"
// What a flying thing leaves in the air: tongues of a few flat colours that
// tear and wear away from the edges in.

// The newest first.
uniform vec3 tones[4];
// Big pixels from edge to edge, and in a metre of it.
uniform vec2 grain = vec2(60.0, 8.0);

void vertex() {
	// Trail3D hands over which way it runs and half its width, and its shader
	// turns it to the camera.
	if (dot(CUSTOM0.xyz, CUSTOM0.xyz) > 0.0) {
		vec3 eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		VERTEX += CUSTOM0.w * normalize(cross(VERTEX - eye, CUSTOM0.xyz));
	}
}

void fragment() {
	vec2 at = chunky(UV, grain);
	// 1 where it is new and 0 at its end.
	float fresh = floor(COLOR.a * 12.0 + 0.5) / 12.0;
	// It starts narrow, inside the thing that leaves it.
	float side = abs(at.y - 0.5) * 2.0 / min(0.45 + (1.0 - COLOR.a) * 7.0, 1.0);
	float lick = noise(vec2(at.x * 7.0, at.y * 2.6)) * 0.6 + noise(vec2(at.x * 19.0, at.y * 6.0 + 9.0)) * 0.4;
	float heat = fresh * 1.15 - side * 0.74 + (lick - 0.5) * (1.75 - fresh);
	if (heat < 0.2) {
		discard;
	}
	ALBEDO = for_screen(tones[heat > 0.86 ? 0 : (heat > 0.6 ? 1 : (heat > 0.38 ? 2 : 3))]);
}
