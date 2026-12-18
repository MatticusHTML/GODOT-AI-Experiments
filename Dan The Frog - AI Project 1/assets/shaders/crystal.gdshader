shader_type spatial;
render_mode unshaded;
// Floating crystals: each one spins and bobs on its own.

varying vec4 tint;

void vertex() {
	float id = float(INSTANCE_ID);
	float a = TIME * (0.5 + fract(id * 0.37)) + id;
	mat2 spin = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	VERTEX.xz = spin * VERTEX.xz;
	NORMAL.xz = spin * NORMAL.xz;
	VERTEX.y += sin(TIME * 1.3 + id) * 0.45;
	tint = COLOR;
}

void fragment() {
	float rim = pow(max(1.0 - abs(dot(NORMAL, VIEW)), 0.0), 1.5);
	ALBEDO = tint.rgb * (0.8 + rim * 2.6);
}
