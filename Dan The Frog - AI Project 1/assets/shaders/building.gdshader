shader_type spatial;
render_mode unshaded;
// Black city towers with randomly lit neon windows. INSTANCE color = window color.

uniform float dark_windows = 0.72; // 0 = every window lit, 1 = every window dark

varying vec3 local;
varying vec3 size;
varying vec4 tint;

float rand(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local = VERTEX * size;
	tint = COLOR;
}

void fragment() {
	vec2 face = vec2(local.x + local.z, local.y) / vec2(4.0, 5.0);
	vec2 id = floor(face);
	vec2 f = fract(face);
	float window = step(0.25, f.x) * step(f.x, 0.75) * step(0.3, f.y) * step(f.y, 0.7);
	float lit = step(dark_windows, rand(id + size.xz));
	float roof = step(size.y * 0.5 - 0.6, local.y);
	ALBEDO = vec3(0.008, 0.006, 0.02) + tint.rgb * (window * lit * 1.8 + roof * 2.5);
}
