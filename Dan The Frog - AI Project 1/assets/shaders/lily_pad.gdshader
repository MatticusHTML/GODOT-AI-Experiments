shader_type spatial;
render_mode unshaded;
// Lily pad with a notch cut out, glowing veins and a bright rim.

varying vec4 tint;
varying vec3 local;

void vertex() {
	tint = COLOR;
	local = VERTEX;
}

void fragment() {
	vec2 p = local.xz;
	float angle = atan(p.y, p.x);
	float r = length(p);
	if (abs(angle) < 0.28 && r > 0.12) {
		discard;
	}
	float rim = smoothstep(0.88, 0.97, r);
	float vein = 1.0 - smoothstep(0.02, 0.07, abs(fract(angle * 1.9) - 0.5) * r);
	ALBEDO = tint.rgb * (0.2 + rim * 1.9 + vein * 0.55);
}
