shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The sun in a black sky: a small white disc with a soft glare and faint streaks.
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p), a = atan(p.y, p.x);
	float c = smoothstep(0.075, 0.062, r) * 9.0 + exp(-r * 14.0) * 1.2 + exp(-r * 4.2) * 0.12;
	c += pow(abs(cos(a * 3.0 + 0.4)), 60.0) * exp(-r * 6.0) * 0.5;
	ALBEDO = vec3(1.0, 0.97, 0.92) * c * smoothstep(1.0, 0.7, r);
}
