shader_type canvas_item;
// Shows only the part of a leaf on one side of the fold while it turns. Every
// card on the leaf uses it too, through "use parent material".

// The fold's two ends, where they are on the screen.
uniform vec2 top;
uniform vec2 bottom;
// 1 keeps what is left of the fold, -1 what is right of it.
uniform float side = 1.0;

varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 along = bottom - top;
	vec2 from = at - top;
	COLOR.a *= step(0.0, (along.x * from.y - along.y * from.x) * side);
}
