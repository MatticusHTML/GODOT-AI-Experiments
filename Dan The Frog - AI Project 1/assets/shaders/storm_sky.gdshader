shader_type sky;
// A red and purple storm, with lightning every few seconds.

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
	if (AT_CUBEMAP_PASS) {
		COLOR = vec3(0.03, 0.0, 0.015); // nothing reflects the sky here, so keep this pass free
	} else {
	vec3 d = EYEDIR;
	vec3 drift = vec3(TIME * 0.02, 0.0, TIME * 0.012);
	float cloud = noise(d * 2.4 + drift) * 0.6 + noise(d * 5.5 + drift * 2.0) * 0.3 + noise(d * 12.0) * 0.1;
	vec3 color = mix(vec3(0.028, 0.0, 0.05), vec3(0.34, 0.01, 0.06), smoothstep(0.35, 0.72, cloud));
	color += vec3(0.20, 0.0, 0.32) * smoothstep(0.55, 0.85, noise(d * 3.1 + 17.0));
	color += vec3(0.55, 0.05, 0.02) * pow(max(1.0 - abs(d.y), 0.0), 8.0);

	// Lightning: most 2.6-second windows are calm, some get a double flash.
	float window = floor(TIME / 2.6);
	float t = fract(TIME / 2.6);
	float strike = step(0.55, hash(vec3(window, 3.0, 7.0)));
	float flash = strike * (exp(-t * 14.0) + 0.7 * exp(-abs(t - 0.16) * 30.0));
	color += vec3(0.75, 0.35, 0.95) * flash * smoothstep(0.3, 0.75, cloud);
	COLOR = color * 0.38;
	}
}
