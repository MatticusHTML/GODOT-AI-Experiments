shader_type spatial;
render_mode cull_disabled;
// Painted armor plates: smooth panels with fine seams, small fasteners, slight differences from plate to plate, a little grime.
uniform vec3 tint : source_color = vec3(0.8, 0.83, 0.88);
uniform vec2 plate = vec2(3.0, 2.0);
uniform float metal = 0.25;
uniform float rough = 0.42;
uniform float street_glow = 0.10;
varying float wy;

void vertex() { wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }

float hh(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hh(i), hh(i + vec2(1.0, 0.0)), f.x), mix(hh(i + vec2(0.0, 1.0)), hh(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 u = UV / plate;
	u.x += 0.5 * mod(floor(u.y), 2.0);
	vec2 id = floor(u), f = fract(u);
	// some plates are split again
	if (hh(id + 3.0) > 0.6) { float n = 2.0; u.x *= n; id.x = floor(u.x) + 91.0; f.x = fract(u.x); }
	vec2 e = min(f, 1.0 - f) * plate;
	float d = min(e.x, e.y);
	float aa = max(fwidth(UV.x) + fwidth(UV.y), 0.004);
	float seam = (1.0 - smoothstep(0.018, 0.018 + aa, d)) * (1.0 - smoothstep(0.05, 0.4, aa));
	float bev = (1.0 - smoothstep(0.03, 0.09 + aa, d)) * (1.0 - smoothstep(0.03, 0.2, aa));
	float bolt = 1.0 - smoothstep(0.03, 0.03 + aa, length(e - vec2(0.16)));
	float g = vn(UV * vec2(1.4, 0.18)) * 0.55 + vn(UV * 3.1) * 0.3 + vn(UV * 14.0) * 0.15;
	vec3 c = tint * COLOR.rgb * (0.93 + 0.12 * hh(id));
	c *= 1.0 - 0.22 * smoothstep(0.45, 0.85, g);
	c = mix(c, c * 0.22, seam);
	c = mix(c, c * 0.55, bolt * (1.0 - smoothstep(0.01, 0.05, aa)));
	c *= 1.0 + 0.10 * bev;
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = clamp(rough + 0.22 * (g - 0.4) + 0.1 * hh(id + 7.0), 0.1, 1.0);
	SPECULAR = 0.55;
	EMISSION = c * vec3(1.0, 0.7, 0.45) * street_glow * exp(-max(wy + 11.0, 0.0) * 0.12);
}
