shader_type spatial;
render_mode unshaded;
// Dark swamp water with slow glowing ripples.

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz * 0.06;
	float t = TIME * 0.35;
	float a = sin(p.x * 1.7 + sin(p.y * 1.3 + t) * 2.0);
	float b = sin(p.y * 1.9 + sin(p.x * 1.1 - t * 0.8) * 2.2);
	float ripple = pow(max(1.0 - abs(a + b) * 0.5, 0.0), 9.0);
	float wide = 0.5 + 0.5 * sin(p.x * 0.23 + p.y * 0.31 + t * 0.4);
	vec3 glow = mix(vec3(0.0, 0.85, 0.6), vec3(0.75, 0.1, 0.85), wide);
	ALBEDO = vec3(0.0, 0.014, 0.016) + glow * ripple * 0.42;
}
