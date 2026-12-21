shader_type spatial;
// Zuzu's skin. Painted colors under soft, warm light, like the reference pictures.
// Plain materials went pink and mustard under the game's blue space light, so here colored light is mostly turned
// into plain brightness, the shadows stay a warm orange, and light wraps softly around him.
render_mode ambient_light_disabled;

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D roughness_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness_scale = 1.0;
uniform float richness = 1.16;       // color strength (the game's film look washes bright oranges out)
uniform float glow_low = 0.15;       // how bright he is in the shade: from below, and from above
uniform float glow_high = 0.27;
uniform float shine = 0.14;

void fragment() {
	vec3 c = texture(skin, UV).rgb * tint.rgb;
	float g = dot(c, vec3(0.3, 0.6, 0.1));
	c = max(mix(vec3(g), c, richness), vec3(0.0));
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = c;
	NORMAL_MAP = texture(bumps, UV).rgb;
	ROUGHNESS = clamp(texture(roughness_map, UV).g * roughness_scale, 0.05, 1.0);
	SPECULAR = 0.25;
	EMISSION = c * mix(glow_low, glow_high, up) + c * vec3(1.0, 0.75, 0.5) * edge * 0.22;
}

void light() {
	float bright = dot(LIGHT_COLOR, vec3(0.3, 0.6, 0.1));
	vec3 lc = mix(vec3(bright), LIGHT_COLOR, 0.25) * vec3(1.05, 1.0, 0.92) * ATTENUATION / PI;
	float n = dot(NORMAL, LIGHT);
	float soft = clamp((n + 0.35) / 1.35, 0.0, 1.0);
	// a little red bleeds through where light turns to shade
	vec3 bleed = vec3(0.30, 0.07, 0.02) * smoothstep(-0.35, 0.05, n) * (1.0 - smoothstep(0.05, 0.5, n));
	DIFFUSE_LIGHT += lc * (soft * soft * 0.85 + bleed);
	float h = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
	float tight = 2.0 / max(pow(ROUGHNESS, 3.0), 0.002);
	SPECULAR_LIGHT += lc * pow(h, tight) * shine * smoothstep(0.0, 0.2, n) * PI;
}
