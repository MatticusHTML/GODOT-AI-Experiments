shader_type sky;
// Deep space: stars plus soft purple, blue and magenta nebula clouds.

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void sky() {
	vec3 d = EYEDIR;
	float cloud = noise(d * 2.2) * 0.6 + noise(d * 5.0) * 0.3 + noise(d * 11.0) * 0.1;
	float hue = noise(d * 1.4 + 9.0);
	vec3 nebula = mix(vec3(0.10, 0.03, 0.42), vec3(0.55, 0.02, 0.42), smoothstep(0.35, 0.65, hue));
	nebula = mix(nebula, vec3(0.0, 0.30, 0.48), smoothstep(0.55, 0.8, noise(d * 1.8 + 31.0)));
	vec3 color = nebula * smoothstep(0.38, 0.8, cloud) * 0.75;

	vec3 cell = floor(d * 260.0);
	float star = step(0.9965, hash(cell));
	color += vec3(0.8, 0.85, 1.0) * star * (0.5 + 1.8 * hash(cell + 5.0));
	COLOR = color;
}
