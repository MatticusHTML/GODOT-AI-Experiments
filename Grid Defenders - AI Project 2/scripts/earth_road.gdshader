shader_type spatial;
// Mission 1 Earth test: the highway and side streets. Dark vertex color = asphalt, pale grey = paved shoulder,
// anything colorful (the painted center line) keeps its own color. Textures are laid from above in world space.

uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float asphalt_scale = 0.33;
uniform float paving_scale = 0.2;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	vec3 a = texture(asphalt, wpos.xz * asphalt_scale).rgb;
	vec3 p = texture(paving, wpos.xz * paving_scale).rgb;
	vec3 tex = lum < 0.3 ? a : p * 0.95;
	ALBEDO = sat > 0.2 ? c : tex;
	vec3 n = texture(asphalt_n, wpos.xz * asphalt_scale).xyz * 2.0 - 1.0;
	vec3 wn = normalize(vec3(n.x, 1.0 + n.z, n.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = sat > 0.2 ? 0.6 : 0.88;
}
