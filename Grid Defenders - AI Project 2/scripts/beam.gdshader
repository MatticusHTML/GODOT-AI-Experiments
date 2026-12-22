shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// A searchlight beam: brightest at the lamp, soft at its edges.
uniform vec3 color : source_color = vec3(0.6, 0.8, 1.0);
varying float up;
void vertex() { up = clamp(0.5 - VERTEX.y / 230.0, 0.0, 1.0); }
void fragment() {
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = color * up * up * up * pow(rim, 2.4) * 0.10;
}
