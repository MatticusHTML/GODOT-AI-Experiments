shader_type spatial;
render_mode unshaded, cull_disabled;
// Glowing mushroom cap with bright spots. Color comes from the instance.

varying vec4 tint;
varying vec3 local;

void vertex() {
	tint = COLOR;
	local = VERTEX;
}

void fragment() {
	vec3 n = normalize(local + vec3(0.0001));
	vec2 cell = vec2(atan(n.x, n.z) * 2.55, n.y * 4.5);
	float spot = 1.0 - smoothstep(0.2, 0.28, length(fract(cell) - 0.5));
	float rim = pow(max(1.0 - abs(dot(NORMAL, VIEW)), 0.0), 2.0);
	float under = FRONT_FACING ? 0.0 : 1.0;
	float pulse = 0.88 + 0.12 * sin(TIME * 1.6 + tint.r * 9.0);
	vec3 top = tint.rgb * (0.75 + rim * 1.5) + vec3(1.0, 1.0, 0.85) * spot * 1.6;
	ALBEDO = mix(top, tint.rgb * 2.2, under) * pulse;
}
