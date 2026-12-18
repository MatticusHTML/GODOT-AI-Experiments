shader_type spatial;
render_mode unshaded, cull_disabled;
// Guardrails for race 3: rainbow light running along the barrier.

vec3 rainbow(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	float pulse = 0.75 + 0.25 * sin(UV.y / 4.0 - TIME * 6.0);
	ALBEDO = rainbow(UV.y / 120.0 - TIME * 0.22) * 2.6 * pulse;
}
