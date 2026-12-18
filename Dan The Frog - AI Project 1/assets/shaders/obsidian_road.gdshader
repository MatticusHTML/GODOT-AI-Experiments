shader_type spatial;
render_mode cull_disabled;
// The Citadel's road: polished black stone with lava glowing through the cracks.

uniform float width = 16.0;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

void fragment() {
	float x = (UV.x - 0.5) * width;
	// Cracks: the borders between random cells.
	vec2 p = vec2(x, UV.y) / 4.5;
	vec2 cell = floor(p);
	float first = 8.0;
	float second = 8.0;
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			vec2 c = cell + vec2(float(i), float(j));
			float d = length(c + hash2(c) - p);
			if (d < first) {
				second = first;
				first = d;
			} else if (d < second) {
				second = d;
			}
		}
	}
	float crack = 1.0 - smoothstep(0.015, 0.07, second - first);
	float breathe = 0.65 + 0.35 * sin(TIME * 1.8 + UV.y * 0.06);

	float edge = 1.0 - smoothstep(0.12, 0.30, abs(abs(x) - (width * 0.5 - 0.7)));
	float dash = (1.0 - smoothstep(0.08, 0.20, abs(x))) * step(0.5, fract(UV.y / 12.0));

	ALBEDO = vec3(0.012, 0.006, 0.015);
	ROUGHNESS = 0.22;
	METALLIC = 0.55;
	EMISSION = vec3(1.0, 0.13, 0.03) * crack * 1.5 * breathe
		+ vec3(1.0, 0.7, 0.0) * edge * 3.2
		+ vec3(1.0, 0.08, 0.2) * dash * 3.0;
}
