shader_type spatial;
render_mode unshaded;
// Fireflies: each one drifts in its own little loop and blinks.

varying vec4 tint;
varying float blink;

void vertex() {
	float id = float(INSTANCE_ID);
	float t = TIME * (0.5 + fract(id * 0.173) * 0.7) + id;
	VERTEX += vec3(sin(t) * 1.6, sin(t * 1.7) * 0.9, cos(t * 0.8) * 1.6);
	tint = COLOR;
	blink = 0.35 + 0.65 * smoothstep(-0.2, 0.8, sin(t * 2.3));
}

void fragment() {
	ALBEDO = tint.rgb * blink * 3.0;
}
