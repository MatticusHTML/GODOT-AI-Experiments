// Shared by the blaster shaders (blaster_bolt, blaster_sparks, blaster_flash).
// Careful: do not give anything in here the same name as a uniform in one of those shaders (len, radius, taper...).
// Godot then quietly uses the uniform instead of the local value.

float hash1(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Turns a glowing line in view space (from `head` to `tail`) into a flat card that always faces the camera.
// Seen from the side it is a long streak; seen from behind, down the flight line, it closes up into a round dot.
// corner.x is -1 or 1 (across), corner.y is 0 at the tail and 1 at the head.
//   out_pos    the corner in view space
//   out_uv     x = across, y = along from the tail, both in world units
//   out_dim    x = radius at the head, y = radius at the tail, z = length of the streak
void streak_card(vec3 head, vec3 tail, float rad, float thin, float px_floor, vec2 corner, float pixel,
		out vec3 out_pos, out vec2 out_uv, out vec3 out_dim) {
	const float NEAR_Z = -0.4;
	// whichever end is behind the camera gets pulled up to just in front of it (shots flying at or past the camera)
	if (tail.z > NEAR_Z && head.z < NEAR_Z) {
		tail = mix(head, tail, (NEAR_Z - head.z) / (tail.z - head.z));
	} else if (head.z > NEAR_Z && tail.z < NEAR_Z) {
		head = mix(tail, head, (NEAR_Z - tail.z) / (head.z - tail.z));
	} else if (head.z > NEAR_Z) {
		// all of it is behind the camera: nothing to draw
		out_pos = vec3(0.0, 0.0, 1.0);
		out_uv = vec2(0.0);
		out_dim = vec3(1.0, 1.0, 0.0);
		return;
	}
	float depth = max(-head.z, 0.05);
	vec2 h = head.xy;
	vec2 t = tail.xy / max(-tail.z, 0.05) * depth;
	// far away a thin streak would vanish between two pixels, so it never gets thinner than px_floor
	float floor_r = depth * pixel * px_floor;
	float rh = max(rad, floor_r);
	float rt = max(rad * thin * clamp(depth / max(-tail.z, 0.05), 0.03, 2.0), floor_r * 0.6);
	vec2 d = h - t;
	float span = length(d);
	d = span > 0.0001 ? d / span : vec2(0.0, 1.0);
	vec2 n = vec2(-d.y, d.x);
	float r = max(rh, rt);
	vec2 p = corner.y > 0.5 ? h + d * r : t - d * r;
	p += n * corner.x * r;
	out_pos = vec3(p, -depth);
	out_uv = vec2(corner.x * r, corner.y > 0.5 ? span + r : -r);
	out_dim = vec3(rh, rt, span);
}
