shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
// Wiggly streamers of light. The thin end wiggles the most.

varying float along;

void vertex() {
	along = clamp(VERTEX.y / 3.2 + 0.5, 0.0, 1.0);
	float phase = MODEL_MATRIX[3].x * 4.0;
	VERTEX.x += sin(TIME * 3.0 + along * 7.0 + phase) * 0.55 * along;
	VERTEX.z += cos(TIME * 2.3 + along * 6.0 + phase) * 0.45 * along;
}

void fragment() {
	vec3 color = mix(vec3(0.75, 0.15, 1.0), vec3(1.0, 0.12, 0.25), along);
	ALBEDO = color * 2.4 * (1.0 - along * 0.8);
}
