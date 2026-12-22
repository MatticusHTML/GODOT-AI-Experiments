shader_type sky;
// A clear autumn night: stars, drifting clouds lit from behind and a big pale moon.
uniform vec3 moon_dir = vec3(-0.45, 0.42, -0.78);
float hash(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float vn(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
float fbm(vec3 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 5; i++) { s += a * vn(p); p = p * 2.03 + 1.7; a *= 0.5; } return s; }
void sky() {
	vec3 d = EYEDIR; float up = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(vec3(0.105, 0.075, 0.17), vec3(0.010, 0.016, 0.055), pow(up, 0.55));
	vec3 md = normalize(moon_dir); float m = dot(d, md);
	c += vec3(0.20, 0.24, 0.42) * pow(max(m, 0.0), 14.0) * 0.45;
	if (!AT_CUBEMAP_PASS) {
		vec3 g = d * 170.0; vec3 id = floor(g); float h = hash(id);
		c += vec3(0.8, 0.87, 1.0) * step(0.9945, h) * smoothstep(0.45, 0.05, length(fract(g) - 0.5)) * (0.5 + 0.5 * sin(TIME * 2.0 + h * 900.0)) * smoothstep(0.02, 0.25, d.y);
	}
	float disk = smoothstep(0.99655, 0.99675, m);
	vec3 t = normalize(cross(vec3(0, 1, 0), md)); vec3 b = cross(md, t); vec2 q = vec2(dot(d, t), dot(d, b)) * 11.0;
	float crater = fbm(vec3(q * 3.2, 2.0));
	c = mix(c, vec3(0.95, 0.96, 0.88) * (0.62 + 0.75 * smoothstep(0.32, 0.62, crater)), disk);
	vec3 cp = vec3(d.xz / (d.y + 0.22) * 1.25, 0.0) + vec3(TIME * 0.006, 0.0, TIME * 0.003);
	float cl = smoothstep(0.46, 0.80, fbm(cp)) * smoothstep(0.0, 0.18, d.y);
	vec3 cc = mix(vec3(0.045, 0.040, 0.085), vec3(0.34, 0.38, 0.52), pow(max(m, 0.0), 9.0));
	c = mix(c, cc, cl * mix(0.85, 0.55, disk));
	COLOR = c;
}
