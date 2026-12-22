shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A flat ribbon. Only the part between `tail` and `head` shows.

uniform vec4 color : source_color = vec4(1.0);
uniform float head = 1.0;
uniform float tail = 0.0;
uniform float alpha = 1.0;

void fragment() {
	if (UV.x > head || UV.x < tail) {
		discard;
	}
	ALBEDO = color.rgb;
	ALPHA = color.a * alpha;
}
