shader_type spatial;
// Boulders on the Moon: broken gray rock with dust on top.
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 mp;
varying vec3 wn;
void vertex() { mp = VERTEX * length(MODEL_MATRIX[0].xyz); wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	vec3 w = pow(abs(wn), vec3(4.0)); w /= w.x + w.y + w.z;
	vec3 t = texture(rock, mp.zy * 0.3).rgb * w.x + texture(rock, mp.xz * 0.3).rgb * w.y + texture(rock, mp.xy * 0.3).rgb * w.z;
	float g = dot(t, vec3(0.33));
	vec3 c = vec3(1.0, 0.97, 0.92) * (0.08 + 0.5 * g);
	c = mix(c, vec3(0.20, 0.195, 0.185), smoothstep(0.55, 0.9, wn.y) * 0.75);
	ALBEDO = c;
	vec3 nm = (texture(rock_n, mp.zy * 0.3).xyz * w.x + texture(rock_n, mp.xz * 0.3).xyz * w.y + texture(rock_n, mp.xy * 0.3).xyz * w.z) * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nm.x, 0.0, nm.y, 0.0)).xyz * 0.6);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
