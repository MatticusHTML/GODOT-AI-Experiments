shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
// Glowing light trail. COLOR.rgb is the trail color, COLOR.a is how much is left of it.
// UV.x goes 0..1 across the ribbon: bright edges and a hot center, like a light cycle.

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float body = 0.45 + 0.55 * (1.0 - smoothstep(0.0, 0.5, x));
	float edge = smoothstep(0.78, 0.95, x);
	ALBEDO = COLOR.rgb * COLOR.a * (body + edge) * 3.2;
}
