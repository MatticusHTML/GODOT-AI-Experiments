shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
// A flickering cartoon flame on a cone: white-yellow at the base, red at the tip.

varying float up;

void vertex() {
	float height = 1.0 - UV.y;
	up = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	float t = TIME * 11.0 + MODEL_MATRIX[3].x * 7.0 + MODEL_MATRIX[3].z * 3.0;
	VERTEX.xz *= 0.85 + 0.25 * sin(t + VERTEX.y * 9.0);
	VERTEX.x += sin(t * 0.7 + VERTEX.y * 6.0) * 0.07;
}

void fragment() {
	float edge = pow(max(abs(dot(NORMAL, VIEW)), 0.0001), 1.2);
	vec3 color = mix(vec3(3.2, 2.0, 0.4), vec3(2.6, 0.15, 0.05), up);
	ALBEDO = color * edge * (1.0 - up * 0.75);
}
