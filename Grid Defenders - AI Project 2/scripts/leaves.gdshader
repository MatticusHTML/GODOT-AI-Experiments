shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float street_glow = 0.0;
varying vec3 inst;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float s = sin(TIME * 1.6 + w.x * 0.3 + w.z * 0.2 + VERTEX.y * 0.4) + 0.5 * sin(TIME * 3.7 + VERTEX.x * 2.0 + w.z);
	VERTEX.xz += vec2(0.05, 0.03) * s * COLOR.a;
	float r = fract(sin(dot(w.xz, vec2(3.1, 7.7))) * 4375.5);
	inst = mix(vec3(0.82, 0.95, 0.7), vec3(1.15, 1.0, 0.62), r);
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	ALBEDO = t.rgb * COLOR.rgb * tint * inst;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = t.rgb * vec3(0.5, 0.55, 0.15);
	EMISSION = ALBEDO * vec3(1.0, 0.6, 0.3) * street_glow * (1.0 - COLOR.a);
}
