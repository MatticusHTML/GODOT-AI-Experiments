shader_type spatial;
render_mode cull_disabled;
// Building walls: a tiling texture in meters, dirt that gathers low down and streaks under ledges, and the warm glow of the
// street on the lowest floors. COLOR tints it (and darkens undersides).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float scale = 0.4;
uniform vec3 tint : source_color = vec3(1.0);
uniform float metal = 0.0;
uniform float rough_mul = 1.0;
uniform float dirt = 0.35;
uniform float street_glow = 0.0;
uniform float ground = -11.0;
uniform float gray = 0.0;          // 1 = use only the brightness of the texture, so the tint decides the color
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float hh(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hh(i), hh(i + vec2(1.0, 0.0)), f.x), mix(hh(i + vec2(0.0, 1.0)), hh(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV * scale;
	vec3 a = texture(albedo_tex, uv).rgb;
	a = mix(a, texture(albedo_tex, uv.yx * 0.31 + 0.2).rgb, 0.22);
	a = mix(a, vec3(dot(a, vec3(0.33))) * 1.7, gray);
	float st = vn(vec2(UV.x * 1.7, UV.y * 0.12)) * 0.6 + vn(UV * 0.35) * 0.4;
	float y = wpos.y - ground;
	float dd = dirt * (smoothstep(0.35, 0.8, st) * 0.7 + 0.8 * exp(-y * 0.35));
	a *= tint * COLOR.rgb;
	a = mix(a, a * vec3(0.42, 0.38, 0.33), clamp(dd, 0.0, 0.85));
	ALBEDO = a;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = clamp(texture(rough_tex, uv).r * rough_mul, 0.08, 1.0);
	METALLIC = metal;
	SPECULAR = 0.4;
	EMISSION = a * vec3(1.0, 0.6, 0.3) * street_glow * exp(-max(y, 0.0) * 0.16);
}
