shader_type spatial;
render_mode cull_disabled;
// Wooden boardwalk road with neon edge strips. UV.x = 0..1 across, UV.y = meters along.

uniform vec4 edge_color : source_color = vec4(0.6, 1.0, 0.2, 1.0);
uniform vec4 line_color : source_color = vec4(1.0, 0.2, 0.8, 1.0);
uniform float width = 16.0;

float rand(float n) {
	return fract(sin(n * 91.345) * 47453.21);
}

void fragment() {
	float x = (UV.x - 0.5) * width;
	float plank = UV.y / 1.1;
	float shade = 0.6 + 0.7 * rand(floor(plank));
	float gap = 1.0 - smoothstep(0.03, 0.09, min(fract(plank), 1.0 - fract(plank)));
	vec3 wood = vec3(0.085, 0.048, 0.026) * shade * (1.0 - gap * 0.9);

	float edge = 1.0 - smoothstep(0.12, 0.30, abs(abs(x) - (width * 0.5 - 0.7)));
	float dash = (1.0 - smoothstep(0.08, 0.20, abs(x))) * step(0.5, fract(UV.y / 12.0));

	ALBEDO = wood;
	ROUGHNESS = 0.55;
	EMISSION = wood * 0.35 + edge_color.rgb * (edge * 3.2 + gap * 0.035) + line_color.rgb * dash * 2.6;
}
