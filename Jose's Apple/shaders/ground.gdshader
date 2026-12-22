shader_type spatial;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 w;

void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float a = texture(noise_tex, w.xz * 0.11).r;
	float b = texture(noise_tex, w.xz * 0.9).r;
	float far = smoothstep(6.0, 16.0, length(w.xz));
	vec3 grass = mix(vec3(0.085, 0.19, 0.03), vec3(0.20, 0.35, 0.06), a * 0.6 + b * 0.4);
	grass = mix(grass, mix(vec3(0.12, 0.26, 0.03), vec3(0.17, 0.33, 0.045), a), far);
	vec3 soil = mix(vec3(0.10, 0.06, 0.035), vec3(0.23, 0.15, 0.085), b);
	float bare = smoothstep(1.0, 0.25, length(w.xz) + (a - 0.5) * 0.9);
	ALBEDO = mix(grass, soil, bare * 0.8);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
