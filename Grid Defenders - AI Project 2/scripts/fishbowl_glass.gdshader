shader_type spatial;
// Wobble's fishbowl: water-filled glass you can see straight through from every side.
// Clear and faintly teal in the middle, a bright rim at the edges, glints from the sky, and slow light ripples.
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform vec3 water = vec3(0.45, 0.85, 1.0);
uniform vec3 rim_color = vec3(0.8, 0.97, 1.0);
uniform float clear_alpha = 0.07;
uniform float rim_alpha = 0.55;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	// slow caustic ripples drifting over the glass
	vec3 p = local_pos * 7.0;
	float rip = sin(p.x * 1.7 + TIME * 1.1) * sin(p.y * 1.3 - TIME * 0.8) * sin(p.z * 1.9 + TIME * 0.6);
	rip = smoothstep(0.55, 0.95, rip);
	ALBEDO = mix(water, rim_color, f);
	EMISSION = water * rip * 0.12 + rim_color * f * 0.08;
	ALPHA = clamp(clear_alpha + rip * 0.05 + f * rim_alpha, 0.0, 0.85);
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.9;
}
