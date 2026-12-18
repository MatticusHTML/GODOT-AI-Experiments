shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
// Soft shafts of colored light.

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	float soft = pow(max(abs(dot(NORMAL, VIEW)), 0.0001), 2.5);
	float breathe = 0.7 + 0.3 * sin(TIME * 1.2 + tint.r * 7.0 + tint.b * 3.0);
	ALBEDO = tint.rgb * soft * breathe * 0.22;
}
