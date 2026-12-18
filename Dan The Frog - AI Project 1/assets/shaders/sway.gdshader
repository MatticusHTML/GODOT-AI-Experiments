shader_type spatial;
render_mode unshaded;
// Reeds and vines: the top of each strand sways, and it glows more toward the tip.

varying vec4 tint;
varying float up;

void vertex() {
	tint = COLOR;
	up = VERTEX.y + 0.5;
	float phase = MODEL_MATRIX[3].x * 0.7 + float(INSTANCE_ID) * 1.3;
	VERTEX.x += sin(TIME * 1.4 + phase) * 0.55 * up * up;
	VERTEX.z += cos(TIME * 1.1 + phase) * 0.4 * up * up;
}

void fragment() {
	ALBEDO = tint.rgb * (0.25 + up * up * 2.3);
}
