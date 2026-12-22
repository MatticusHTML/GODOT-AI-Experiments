shader_type spatial;
render_mode cull_disabled;
// What shows inside a torn-open ship: machinery or bare ripped metal. COLOR.r is how hot it is there (painted in
// Blender along the edges of the holes): hot metal glows and flickers like embers.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float metal = 0.4;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec3 t = texture(picture, UV).rgb;
	ALBEDO = t * 0.85;
	METALLIC = metal;
	ROUGHNESS = 0.55;
	float n = soft(UV * 26.0) * 0.65 + soft(UV * 61.0) * 0.35;
	float glow = smoothstep(0.42, 0.75, n + COLOR.r * 0.55 - 0.3) * COLOR.r;
	glow *= 0.75 + 0.25 * sin(TIME * 5.0 + n * 20.0);
	EMISSION = vec3(1.0, 0.24, 0.04) * glow * 3.0;
}
