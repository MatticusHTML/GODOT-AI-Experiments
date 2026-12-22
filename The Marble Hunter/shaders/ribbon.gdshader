shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
// The streak behind a boosting marble. UV.x = across, UV.y = 0 at the marble, 1 at the end. COLOR.a = how strong the boost is.
uniform vec3 c1 : source_color; uniform vec3 c2 : source_color; uniform int style = 0;
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0), e = 1.0 - UV.y;
	float a = smoothstep(1.0, 0.55, x) * e * e; vec3 c = mix(c1, c2, smoothstep(0.55, 0.0, x));
	if (style == 1) { a *= 0.6 + 0.6 * sin(UV.y * 22.0 - TIME * 30.0 + x * 5.0); c = mix(c2, c1, UV.y); }
	else if (style == 2) { a *= 0.35 + 0.65 * smoothstep(0.35, 0.8, x); }
	else if (style == 3) { float z = abs(UV.x * 2.0 - 1.0 - 0.55 * (abs(fract(UV.y * 4.0 - TIME * 5.0) * 2.0 - 1.0) * 2.0 - 1.0)); a = (smoothstep(0.32, 0.05, z) * 1.5 + 0.12) * e; c = mix(c1, c2, smoothstep(0.3, 0.05, z)); }
	else if (style == 4) { c = mix(c1, c2, step(0.5, fract(UV.y * 6.0 + UV.x * 0.8 - TIME * 3.0))); a *= 0.8; }
	ALBEDO = c * 1.1; ALPHA = clamp(a, 0.0, 1.0) * COLOR.a * 0.75;
}
