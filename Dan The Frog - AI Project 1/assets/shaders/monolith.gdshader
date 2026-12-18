shader_type spatial;
render_mode unshaded;
// Floating slab with glowing edges. Each one bobs and turns at its own pace.

varying vec4 tint;
varying vec3 local;

void vertex() {
	float id = MODEL_MATRIX[3].x * 0.13 + float(INSTANCE_ID);
	float a = TIME * 0.18 + id;
	local = VERTEX;
	mat2 spin = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	VERTEX.xz = spin * VERTEX.xz;
	NORMAL.xz = spin * NORMAL.xz;
	VERTEX.y += sin(TIME * 0.7 + id) * 0.08;
	tint = COLOR;
}

void fragment() {
	vec3 a = abs(local) * 2.0;
	vec3 near = step(vec3(0.93), a);
	float edge = step(1.5, near.x + near.y + near.z);
	float rune = step(0.82, fract(local.y * 6.0)) * step(abs(local.x), 0.12);
	ALBEDO = vec3(0.015, 0.006, 0.022) + tint.rgb * (edge * 2.6 + rune * 2.0);
}
