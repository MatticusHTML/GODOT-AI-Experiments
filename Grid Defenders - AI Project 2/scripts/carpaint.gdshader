shader_type spatial;
// Car paint: every car picks its own color, from its place on the street (parked) or the "paint" value (moving traffic).
uniform vec4 fixed : source_color = vec4(0.0);
instance uniform float paint = -1.0;
varying flat vec3 body;

void vertex() {
	float r = paint >= 0.0 ? paint : fract(sin(dot(floor(MODEL_MATRIX[3].xz * 4.0), vec2(12.98, 78.23))) * 43758.5);
	vec3 c[10] = { vec3(0.62, 0.63, 0.65), vec3(0.025, 0.027, 0.03), vec3(0.42, 0.025, 0.03), vec3(0.03, 0.10, 0.32), vec3(0.16, 0.17, 0.19),
		vec3(0.55, 0.52, 0.46), vec3(0.02, 0.17, 0.15), vec3(0.62, 0.22, 0.03), vec3(0.70, 0.70, 0.69), vec3(0.09, 0.05, 0.16) };
	body = c[int(floor(r * 9.99))];
	// models that come with their own color (taxi, bus stripe) keep it
	float own = max(COLOR.r, max(COLOR.g, COLOR.b)) - min(COLOR.r, min(COLOR.g, COLOR.b));
	body = mix(body, COLOR.rgb, step(0.12, own));
	body = mix(body, fixed.rgb, fixed.a);
}

void fragment() {
	ALBEDO = body;
	METALLIC = 0.25;
	ROUGHNESS = 0.32;
	CLEARCOAT = 0.9;
	CLEARCOAT_ROUGHNESS = 0.06;
	EMISSION = body * vec3(1.0, 0.62, 0.32) * 0.10;
}
