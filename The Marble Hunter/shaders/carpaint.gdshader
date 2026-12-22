shader_type spatial;
instance uniform float paint : instance_index(2) = 0.3;
varying flat vec3 body;
void vertex() {
	vec3 c[8] = { vec3(0.42, 0.03, 0.03), vec3(0.04, 0.13, 0.36), vec3(0.62, 0.55, 0.40), vec3(0.03, 0.20, 0.16), vec3(0.62, 0.34, 0.05), vec3(0.55, 0.57, 0.60), vec3(0.22, 0.05, 0.22), vec3(0.10, 0.24, 0.42) };
	float own = max(COLOR.r, max(COLOR.g, COLOR.b)) - min(COLOR.r, min(COLOR.g, COLOR.b));
	body = mix(c[int(floor(paint * 7.99))], COLOR.rgb, step(0.12, own));
}
void fragment() { ALBEDO = body; METALLIC = 0.25; ROUGHNESS = 0.3; CLEARCOAT = 0.9; CLEARCOAT_ROUGHNESS = 0.08; }
