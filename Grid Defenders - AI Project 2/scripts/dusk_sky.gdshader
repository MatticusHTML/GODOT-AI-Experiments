shader_type sky;
// Mission 1's evening sky: a warm low sun, layered clouds lit from underneath, and the first stars up high.
uniform vec3 top : source_color = vec3(0.075, 0.17, 0.42);
uniform vec3 mid : source_color = vec3(0.34, 0.45, 0.68);
uniform vec3 low : source_color = vec3(1.0, 0.56, 0.28);
uniform vec3 sun_side : source_color = vec3(1.0, 0.72, 0.36);
uniform vec3 sun_dir = vec3(0.55, 0.25, -0.72);
uniform vec3 brood : source_color = vec3(0.35, 0.75, 0.25);

float hh(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hh(i), hh(i + vec2(1.0, 0.0)), f.x), mix(hh(i + vec2(0.0, 1.0)), hh(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float s = 0.0, a = 0.5;
	for (int i = 0; i < 6; i++) { s += vn(p) * a; p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 3.1; a *= 0.5; }
	return s;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 s = normalize(sun_dir);
	float y = max(d.y, 0.0);
	float az = dot(normalize(vec3(d.x, 0.001, d.z)), normalize(vec3(s.x, 0.0, s.z))) * 0.5 + 0.5;
	vec3 hor = mix(vec3(0.78, 0.48, 0.5), low, pow(az, 1.6));
	vec3 c = mix(hor, mid, smoothstep(0.0, 0.26, y));
	c = mix(c, top, smoothstep(0.18, 0.85, y));
	float sd = max(dot(d, s), 0.0);
	c += sun_side * (pow(sd, 6.0) * 0.32 + pow(sd, 60.0) * 0.7) + vec3(1.0, 0.86, 0.6) * smoothstep(0.9988, 0.9994, sd) * 14.0;
	if (d.y > 0.012) {
		// high thin streaks, then heavier banks lower down, each lit from the sun's side
		vec2 p = d.xz / (d.y + 0.10);
		float hi = fbm(p * vec2(0.55, 1.5) + 4.0);
		float a1 = smoothstep(0.50, 0.82, hi) * 0.55;
		c = mix(c, mix(vec3(0.95, 0.62, 0.55), vec3(1.25, 0.86, 0.55), pow(az, 2.0)), a1 * smoothstep(0.02, 0.16, d.y));
		vec2 q = p * 0.75;
		float n = fbm(q + 11.0);
		float cover = smoothstep(0.49, 0.70, n) * smoothstep(0.012, 0.10, d.y);
		float lit = clamp((n - fbm(q + 11.0 + normalize(s.xz) * 0.22)) * 4.5 + 0.45, 0.0, 1.0);
		vec3 dark = mix(vec3(0.24, 0.25, 0.40), vec3(0.45, 0.27, 0.32), pow(az, 1.5));
		vec3 bright = mix(vec3(0.92, 0.66, 0.62), vec3(1.55, 0.88, 0.45), pow(az, 1.4));
		c = mix(c, mix(dark, bright, lit), cover * 0.92);
	}
	// the sick green glow far ahead, where the Brood are landing
	float gz = max(dot(normalize(vec3(d.x, 0.0, d.z)), normalize(vec3(-0.45, 0.0, -1.0))), 0.0);
	c += brood * pow(gz, 24.0) * exp(-y * 9.0) * 0.34;
	c += vec3(0.9, 0.95, 1.0) * step(0.9975, hh(floor(d.xz / (d.y + 0.4) * 260.0))) * smoothstep(0.45, 0.9, d.y) * 0.5;
	if (d.y < 0.0) { c = mix(hor, vec3(0.16, 0.16, 0.19), smoothstep(0.0, -0.25, d.y)); }
	COLOR = c;
}
