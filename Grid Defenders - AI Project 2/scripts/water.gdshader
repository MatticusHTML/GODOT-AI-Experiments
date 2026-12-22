shader_type spatial;
render_mode cull_disabled;
// Rivers, lakes and the bay: small moving waves over a deep color; the evening sky does the rest through reflections.
uniform vec3 deep : source_color = vec3(0.02, 0.075, 0.1);
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

vec2 g_off(vec2 p) { return vec2(sin(p.y * 0.21 + TIME * 0.3), cos(p.x * 0.17 - TIME * 0.24)) * 2.2; }

vec2 wave(vec2 p, vec2 dir, float f, float s) { return dir * cos(dot(p, dir) * f + TIME * s); }

void fragment() {
	vec2 p = wpos.xz;
	vec2 g = wave(p, normalize(vec2(1.0, 0.3)), 0.35, 1.1) * 0.05 + wave(p, normalize(vec2(-0.4, 1.0)), 0.61, 1.4) * 0.045
		+ wave(p + g_off(p), normalize(vec2(0.7, -0.7)), 1.7, 2.3) * 0.05 + wave(p + g_off(p), normalize(vec2(-0.9, -0.2)), 2.9, 3.1) * 0.04;
	float far = smoothstep(80.0, 900.0, length(wpos - CAMERA_POSITION_WORLD));
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y) * vec3(1.0 - far * 0.7, 1.0, 1.0 - far * 0.7));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = deep;
	ROUGHNESS = 0.07 + 0.2 * far;
	SPECULAR = 0.75;
	METALLIC = 0.0;
}
