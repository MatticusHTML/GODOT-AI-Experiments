shader_type spatial;
render_mode unshaded;
// Simple glow in each instance's own color, brighter around the edges.

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	float rim = pow(max(1.0 - abs(dot(NORMAL, VIEW)), 0.0), 2.0);
	ALBEDO = tint.rgb * (0.55 + rim * 1.6);
}
