shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// The shockwave of a double-fist pound: a low ring of dust and light that runs outward. UV.y = 0 at the ground, 1 at the top.
uniform float fade = 1.0;
void fragment() {
	float n = sin(UV.x * 140.0) * 0.5 + sin(UV.x * 57.0 + TIME * 9.0) * 0.5;
	float h = 1.0 - UV.y;
	float a = pow(h, 1.4 + 0.6 * n);
	ALBEDO = mix(vec3(0.75, 0.62, 0.62), vec3(1.6, 0.42, 0.22), pow(h, 4.0));
	ALPHA = clamp(a, 0.0, 1.0) * fade * 0.85;
}
