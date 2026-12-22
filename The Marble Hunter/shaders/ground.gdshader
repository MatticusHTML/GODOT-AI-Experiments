shader_type spatial;
// The ground of Hollow Pines: lawn, forest floor, streets, sidewalks and garden paths, blended with sharp edges from maps.png
// (r = distance to the curb, g = distance to a path, b = forest, a = distance to a road marking).
uniform sampler2D maps : filter_linear, repeat_disable;
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D forest : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D forest_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D paving : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D paving_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.545); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	vec4 m = texture(maps, p / 320.0 + 0.5);
	float road = (m.r - 0.5) * 16.0, path = (m.g - 0.5) * 8.0, dash = m.a * 4.0;
	float n1 = noise(p * 0.11), n2 = noise(p * 0.9), n3 = noise(p * 4.0);
	float aa = clamp(fwidth(road), 0.02, 0.6);
	// lawn: two sizes of the same grass so it does not repeat, mown stripes, dry patches
	vec3 g = mix(texture(grass, p * 0.32).rgb, texture(grass, p.yx * 0.071 + 0.3).rgb, 0.45);
	g *= mix(vec3(0.50, 0.72, 0.50), vec3(0.88, 0.86, 0.50), smoothstep(0.35, 0.8, n1 * 0.7 + n2 * 0.3)) * (0.8 + 0.4 * n3);
	vec3 f = texture(forest, p * 0.24).rgb * vec3(0.72, 0.62, 0.52);
	float wood = smoothstep(0.35, 0.65, m.b + (n2 - 0.5) * 0.5);
	vec3 col = mix(g, f, wood);
	vec3 nm = mix(texture(grass_n, p * 0.32).rgb, texture(forest_n, p * 0.24).rgb, wood);
	float ro = 0.95;
	// garden paths: worn earth and stone
	float pa = 1.0 - smoothstep(-0.10, 0.12, path + (n3 - 0.5) * 0.25);
	vec3 pc = mix(texture(soil, p * 0.4).rgb * 1.25, texture(paving, p * 0.5).rgb * vec3(1.0, 0.92, 0.8), smoothstep(0.0, -0.3, path));
	col = mix(col, pc, pa); nm = mix(nm, texture(paving_n, p * 0.5).rgb, pa);
	// sidewalk with slabs, then the street
	float walk = 1.0 - smoothstep(2.1 - aa, 2.1 + aa, road);
	vec3 wc = texture(paving, p * 0.35).rgb * vec3(0.86, 0.88, 0.95) * (0.8 + 0.3 * n2);
	wc *= mix(0.55, 1.0, smoothstep(0.0, 0.12, abs(road - 2.05)));
	col = mix(col, wc, walk); nm = mix(nm, texture(paving_n, p * 0.35).rgb, walk); ro = mix(ro, 0.75, walk);
	float street = 1.0 - smoothstep(-aa, aa, road);
	vec3 a = texture(asphalt, p * 0.21).rgb * (0.62 + 0.35 * n1) * vec3(0.92, 0.95, 1.05);
	float crack = smoothstep(0.035, 0.0, abs(noise(p * 0.45 + n2 * 0.7) - 0.5)) * smoothstep(0.45, 0.7, n1);
	a *= 1.0 - crack * 0.65;
	float mark = (1.0 - smoothstep(0.05, 0.13, dash)) * (0.55 + 0.45 * step(0.35, n3));
	a = mix(a, vec3(0.75, 0.60, 0.22), mark * 0.85);
	float puddle = smoothstep(0.62, 0.70, noise(p * 0.23 + 7.0)) * smoothstep(0.0, -0.8, road);
	a *= 1.0 - puddle * 0.5;
	col = mix(col, a, street); nm = mix(nm, mix(texture(asphalt_n, p * 0.21).rgb, vec3(0.5, 0.5, 1.0), puddle), street);
	ro = mix(ro, mix(0.80, 0.24, puddle), street);
	ALBEDO = col; NORMAL_MAP = nm; ROUGHNESS = ro; SPECULAR = mix(0.25, 0.42, street);
}
