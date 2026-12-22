shader_type canvas_item;
// The painted background, filled to the screen, with a slow drift, crawling mist and a dark edge.
uniform float mist = 1.0;
uniform float dim = 1.0;
uniform float left_dark = 0.0;
uniform vec2 view = vec2(1280.0, 720.0);
uniform vec2 drift = vec2(0.0);
uniform float zoom = 1.04;
uniform float img = 1.5;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.545); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y); }
void fragment() {
	float asp = view.x / view.y; vec2 s = asp > img ? vec2(1.0, img / asp) : vec2(asp / img, 1.0);
	vec2 uv = 0.5 + (UV - 0.5) * s / zoom + drift;
	vec3 c = texture(TEXTURE, uv).rgb;
	vec2 q = UV * vec2(3.0 * asp, 5.0);
	float n = noise(q + vec2(TIME * 0.12, 0.0)) * 0.6 + noise(q * 2.1 - vec2(TIME * 0.17, TIME * 0.03)) * 0.4;
	c += vec3(0.30, 0.34, 0.50) * smoothstep(0.45, 0.95, n) * smoothstep(0.42, 0.95, UV.y) * 0.42 * mist;
	c *= mix(1.0, smoothstep(-0.25, 0.62, UV.x), left_dark);
	c *= 1.0 - 0.55 * smoothstep(0.45, 0.95, length((UV - 0.5) * vec2(1.1, 1.0)));
	COLOR = vec4(c * dim, 1.0);
}
