shader_type sky;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 c = mix(vec3(0.72, 0.88, 0.95), vec3(0.16, 0.45, 0.86), pow(smoothstep(0.0, 0.75, h), 0.7));
	c = mix(c, vec3(1.0, 0.90, 0.70), pow(1.0 - h, 9.0) * 0.45);
	vec2 p = EYEDIR.xz / (h + 0.22);
	float n = texture(noise_tex, p * 0.13).r * 0.62 + texture(noise_tex, p * 0.38 + 0.3).r * 0.27 + texture(noise_tex, p * 1.1).r * 0.11;
	float up = texture(noise_tex, p * 0.13 + LIGHT0_DIRECTION.xz * 0.02).r;
	float cl = smoothstep(0.52, 0.66, n) * smoothstep(0.02, 0.16, h);
	c = mix(c, mix(vec3(0.78, 0.84, 0.92), vec3(1.0, 0.985, 0.95), smoothstep(-0.12, 0.10, n - up + 0.05)), cl * 0.92);
	float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	c += vec3(1.0, 0.85, 0.55) * (pow(s, 900.0) * 4.0 + pow(s, 12.0) * 0.18);
	COLOR = EYEDIR.y < 0.0 ? mix(c, vec3(0.30, 0.42, 0.16), smoothstep(0.0, -0.08, EYEDIR.y)) : c;
	// soft layers of far hills
	float az = atan(EYEDIR.x, EYEDIR.z);
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		float top = 0.125 - k * 0.030 + sin(az * (3.0 + k * 2.0) + k * 2.3) * 0.022 + sin(az * (9.0 + k * 4.0) + k) * 0.007 + (i == 2 ? texture(noise_tex, vec2(az * 3.0, 0.4)).r * 0.022 : 0.0);
		vec3 hill = i == 0 ? vec3(0.42, 0.62, 0.78) : (i == 1 ? vec3(0.27, 0.50, 0.50) : vec3(0.13, 0.32, 0.17));
		COLOR = mix(COLOR, hill, smoothstep(top + 0.0015, top - 0.0015, EYEDIR.y));
	}
}
