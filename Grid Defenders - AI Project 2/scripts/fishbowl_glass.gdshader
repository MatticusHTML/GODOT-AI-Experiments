shader_type spatial;
// Wobble's fishbowl: water-filled glass you can see straight through from every side.
// Clear and faintly teal in the middle, a bright rim at the edges, glints from the sky, and slow light ripples.
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform vec3 water = vec3(0.45, 0.85, 1.0);
uniform vec3 rim_color = vec3(0.8, 0.97, 1.0);
uniform float clear_alpha = 0.07;
uniform float rim_alpha = 0.55;
uniform float cracks = 0.0;          // 0 = whole, 1 to 3 = more and bigger cracks (ship_damage.gd)

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

float hash(float n) {
	return fract(sin(n * 91.7) * 43758.5453);
}

// One star-shaped crack around a hit: spokes running out, joined by broken rings. dir = where, r = how far it reaches.
float star(vec3 p, vec3 dir, float r, float seed) {
	vec3 z = normalize(dir);
	float d = acos(clamp(dot(p, z), -1.0, 1.0));
	if (d > r) {
		return 0.0;
	}
	vec3 x = normalize(cross(z, vec3(0.31, 0.9, 0.17)));
	vec3 y = cross(z, x);
	const float N = 11.0;
	float k = (atan(dot(p, y), dot(p, x)) / 6.28318 + 0.5) * N;
	float id = floor(k);
	float off = (hash(id + seed) - 0.5) * 0.55 + 0.10 * sin(d * 38.0 + id * 9.0);
	float w = 0.019 * (1.0 - 0.65 * d / r);
	float line = smoothstep(w, w * 0.3, abs(fract(k) - 0.5 - off) * 6.28318 / N * d) * step(d, r * (0.5 + 0.5 * hash(id * 3.1 + seed)));
	for (float j = 0.0; j < 3.0; j++) {
		float rr = r * (0.18 + 0.2 * j) * (1.0 + 0.22 * (fract(k) - 0.5) * (hash(id + j * 7.0 + seed) > 0.5 ? 1.0 : -1.0));
		line = max(line, smoothstep(w, w * 0.3, abs(d - rr)) * step(0.35, hash(id * 1.7 + j * 5.0 + seed)));
	}
	return max(line, smoothstep(0.05, 0.015, d) * 0.8);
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
	if (cracks > 0.5) {
		vec3 q = normalize(local_pos);
		float s = star(q, vec3(-0.62, 0.45, 0.45), 0.26 + 0.15 * cracks, 1.0);
		s = max(s, star(q, vec3(0.70, 0.38, -0.60), 0.16 + 0.15 * cracks, 11.0));
		if (cracks > 1.5) {
			s = max(s, star(q, vec3(0.42, 0.66, 0.62), 0.2 + 0.13 * cracks, 5.0));
			s = max(s, star(q, vec3(-0.35, 0.35, -0.87), 0.12 + 0.12 * cracks, 9.0));
		}
		if (cracks > 2.5) {
			s = max(s, star(q, vec3(0.12, 0.25, 0.96), 0.72, 3.0));
			s = max(s, star(q, vec3(0.75, -0.3, 0.5), 0.5, 7.0));
		}
		ALBEDO = mix(ALBEDO, vec3(0.95, 1.0, 1.0), s);
		EMISSION += vec3(0.5, 0.65, 0.7) * s * 0.6;
		ALPHA = max(ALPHA, s * 0.92);
	}
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.9;
}
