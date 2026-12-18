shader_type canvas_item;
render_mode blend_add;
// Streaks of light rushing in from the edges of the screen. `amount` goes 0..1.

uniform vec4 color : source_color = vec4(0.6, 0.9, 1.0, 1.0);
uniform float amount = 0.0;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p * vec2(1.0, 0.75));
	float slice = (atan(p.y, p.x) / 6.28318 + 0.5) * 120.0;
	float id = floor(slice);
	float thin = 1.0 - smoothstep(0.08, 0.34, abs(fract(slice) - 0.5));
	float on = step(0.68, hash(id));
	float run = fract(r * 1.6 - TIME * (1.6 + hash(id + 3.0) * 1.8) + hash(id + 9.0));
	float streak = smoothstep(0.35, 1.0, run);
	float edge = smoothstep(0.30, 0.56, r);
	COLOR = vec4(color.rgb * thin * on * streak * edge * amount * 0.75, 1.0);
}
