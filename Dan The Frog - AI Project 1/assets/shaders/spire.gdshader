shader_type spatial;
render_mode unshaded;
// Obsidian spire: black, with a neon rim and lava light climbing up from below.

varying vec4 tint;
varying float up;

void vertex() {
	tint = COLOR;
	up = clamp(VERTEX.y + 0.5, 0.0, 1.0);
}

void fragment() {
	float rim = pow(max(1.0 - abs(dot(NORMAL, VIEW)), 0.0), 5.0);
	float heat = pow(max(1.0 - up, 0.0), 3.5);
	float vein = step(0.93, fract(up * 7.0 - TIME * 0.12));
	ALBEDO = vec3(0.012, 0.004, 0.018) + tint.rgb * (0.025 + rim * 0.75 + vein * 1.3) + vec3(1.3, 0.15, 0.02) * heat;
}
