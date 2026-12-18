shader_type canvas_item;
// A red glow around the edges of the screen. `amount` goes 0..1.

uniform float amount = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float edge = smoothstep(0.55, 1.25, length(p * vec2(0.9, 1.0)));
	COLOR = vec4(0.95, 0.02, 0.09, edge * amount * 0.62);
}
