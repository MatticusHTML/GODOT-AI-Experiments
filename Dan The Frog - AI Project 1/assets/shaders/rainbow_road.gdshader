shader_type spatial;
render_mode unshaded, cull_disabled;
// Race 3's road: rainbow tiles that shimmer and scroll. UV.x = 0..1 across, UV.y = meters along.

uniform float width = 16.0;

vec3 rainbow(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

float rand(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float x = (UV.x - 0.5) * width;
	vec3 color = rainbow(UV.x * 0.82 + UV.y / 210.0 - TIME * 0.07);

	// Glass tiles with darker grout, each twinkling at its own pace.
	vec2 tile = vec2(UV.x * 7.0, UV.y / 3.0);
	vec2 f = fract(tile);
	float grout = smoothstep(0.02, 0.09, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
	float twinkle = 0.75 + 0.25 * sin(TIME * (1.5 + rand(floor(tile)) * 3.0) + rand(floor(tile) + 7.0) * 6.28);

	float edge = 1.0 - smoothstep(0.12, 0.34, abs(abs(x) - (width * 0.5 - 0.6)));
	float wave = pow(max(0.5 + 0.5 * sin(UV.y / 9.0 - TIME * 4.0), 0.0), 8.0);

	vec3 surface = color * (0.30 + 0.42 * grout) * twinkle + color * wave * 0.35;
	ALBEDO = mix(surface, vec3(2.6), edge);
}
