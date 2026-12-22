shader_type spatial;
render_mode cull_disabled;
varying float h;
varying vec3 tone;
void vertex() {
	h = UV.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * 1.7 + w.x * 0.5 + w.z * 0.35) * 0.5 + sin(TIME * 3.3 + w.x * 1.7) * 0.2;
	VERTEX.xz += vec2(s, s * 0.6) * 0.10 * h * h;
	NORMAL = vec3(0.0, 1.0, 0.0);
	tone = INSTANCE_CUSTOM.rgb;
}
void fragment() {
	ALBEDO = mix(vec3(0.03, 0.05, 0.025), vec3(0.16, 0.24, 0.09), h) * tone;
	ROUGHNESS = 0.9; SPECULAR = 0.1; BACKLIGHT = vec3(0.05, 0.09, 0.02);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
