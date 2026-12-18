shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
// Soft pool of neon light on the road under a car.

uniform vec4 color : source_color = vec4(0.0, 1.0, 1.0, 1.0);

void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	float glow = smoothstep(1.0, 0.1, length(d));
	ALBEDO = color.rgb * glow * glow * 2.0;
}
