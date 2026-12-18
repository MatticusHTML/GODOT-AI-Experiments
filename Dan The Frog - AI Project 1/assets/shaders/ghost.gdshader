shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
// A see-through neon echo of a car. color.a is how visible it is.

uniform vec4 color : source_color = vec4(0.0, 0.9, 1.0, 0.4);

void fragment() {
	float rim = pow(max(1.0 - abs(dot(NORMAL, VIEW)), 0.0), 1.3);
	ALBEDO = color.rgb * color.a * (0.45 + rim * 1.6);
}
