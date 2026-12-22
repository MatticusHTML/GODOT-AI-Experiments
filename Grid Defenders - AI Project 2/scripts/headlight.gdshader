shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// The patch of light a car throws on the road ahead of it.
void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);
	p.y = clamp(p.y, 0.0, 1.0);
	float w = mix(0.35, 1.0, p.y);
	float a = (1.0 - smoothstep(0.2, 1.0, abs(p.x) / w)) * smoothstep(0.0, 0.1, p.y) * pow(1.0 - p.y, 1.6);
	ALBEDO = vec3(1.0, 0.86, 0.62) * a * 0.34;
}
