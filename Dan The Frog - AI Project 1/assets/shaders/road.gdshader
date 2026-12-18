shader_type spatial;
render_mode cull_disabled;
// Dark wet-looking road with glowing edge lines and a dashed center line.
// UV.x goes 0..1 across the road, UV.y is meters along the road.

uniform vec4 edge_color : source_color = vec4(0.0, 0.9, 1.0, 1.0);
uniform vec4 line_color : source_color = vec4(1.0, 0.2, 0.8, 1.0);
uniform float width = 16.0;

void fragment() {
	float x = (UV.x - 0.5) * width; // meters from the center line
	float edge = 1.0 - smoothstep(0.12, 0.30, abs(abs(x) - (width * 0.5 - 0.7)));
	float dash = (1.0 - smoothstep(0.08, 0.20, abs(x))) * step(0.5, fract(UV.y / 12.0));
	float cross_line = (1.0 - smoothstep(0.02, 0.09, abs(fract(UV.y / 24.0) - 0.5))) * 0.12;

	ALBEDO = vec3(0.015, 0.015, 0.03);
	ROUGHNESS = 0.28;
	METALLIC = 0.35;
	EMISSION = edge_color.rgb * edge * 3.5
		+ line_color.rgb * dash * 2.8
		+ edge_color.rgb * cross_line;
}
