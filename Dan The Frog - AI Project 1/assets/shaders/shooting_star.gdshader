shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
// Shooting stars: each streak flies along its own length, fades, and starts over.

varying float along;
varying float life;

void vertex() {
	float id = float(INSTANCE_ID);
	life = fract(TIME * (0.10 + fract(id * 0.618) * 0.14) + fract(id * 0.271));
	along = VERTEX.z / 85.0 + 0.5;
	VERTEX.z += life * 900.0 - 450.0;
}

void fragment() {
	float fade = sin(life * 3.14159);
	ALBEDO = mix(vec3(0.5, 0.7, 1.0), vec3(1.0), along) * along * along * fade * 2.2;
}
