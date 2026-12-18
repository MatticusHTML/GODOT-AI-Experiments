shader_type spatial;
render_mode unshaded, cull_disabled;
// Hoops over the road and planet rings: the rainbow spins around the ring.

varying vec3 local;

vec3 rainbow(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	ALBEDO = rainbow(atan(local.x, local.z) / 6.2832 + TIME * 0.12) * 2.4;
}
