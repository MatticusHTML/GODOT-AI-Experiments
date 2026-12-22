shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
varying vec3 inst;
uniform float see = 0.0;      // how far the marble is from the camera: leaves and trunks in between turn see-through
bool hides_marble(vec3 v, vec2 px) {
	float z = -v.z;
	float r = length(v.xy) / max(z, 0.1);
	float gone = max(1.0 - smoothstep(1.5, 3.5, z), (1.0 - smoothstep(see - 1.8, see - 0.6, z)) * (1.0 - smoothstep(0.30, 0.55, r)));
	return gone > fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715)))) * 0.98 + 0.01;
}
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float s = sin(TIME * 1.3 + w.x * 0.3 + w.z * 0.2 + VERTEX.y * 0.4) + 0.5 * sin(TIME * 3.1 + VERTEX.x * 2.0 + w.z);
	VERTEX.xz += vec2(0.06, 0.04) * s * COLOR.a;
	float r = fract(sin(dot(w.xz, vec2(3.1, 7.7))) * 4375.5);
	inst = r < 0.55 ? vec3(0.62, 0.9, 0.62) : (r < 0.8 ? vec3(1.5, 0.82, 0.3) : vec3(1.6, 0.5, 0.26));     // some trees have turned for the fall
}
void fragment() {
	if (see > 0.0 && !IN_SHADOW_PASS && hides_marble(VERTEX, FRAGCOORD.xy)) { discard; }
	vec4 t = texture(leaf_tex, UV);
	ALBEDO = t.rgb * COLOR.rgb * tint * inst;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = t.rgb * inst * 0.35;
}
