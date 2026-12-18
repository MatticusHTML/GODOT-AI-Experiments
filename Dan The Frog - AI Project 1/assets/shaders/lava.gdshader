shader_type spatial;
render_mode unshaded;
// A slow sea of lava with dark crust floating on it.

varying vec3 world;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz * 0.018;
	float t = TIME * 0.06;
	float n = noise(p + vec2(t, -t)) * 0.6 + noise(p * 2.7 - vec2(t * 1.4, t)) * 0.3 + noise(p * 7.0 + t) * 0.1;
	float molten = smoothstep(0.42, 0.62, n);
	float hot = smoothstep(0.6, 0.78, n);
	vec3 color = mix(vec3(0.055, 0.0, 0.015), vec3(1.25, 0.09, 0.02), molten);
	color = mix(color, vec3(2.4, 0.75, 0.08), hot);
	ALBEDO = color;
}
