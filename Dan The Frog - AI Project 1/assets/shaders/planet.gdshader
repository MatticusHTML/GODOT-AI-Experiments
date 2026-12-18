shader_type spatial;
render_mode unshaded;
// A banded neon planet, lit from one side with a glowing rim.

uniform vec4 color_a : source_color = vec4(1.0, 0.2, 0.8, 1.0);
uniform vec4 color_b : source_color = vec4(0.2, 0.4, 1.0, 1.0);

varying vec3 local;

void vertex() {
	local = normalize(VERTEX);
}

void fragment() {
	float bands = 0.5 + 0.5 * sin(local.y * 14.0 + sin(local.x * 5.0 + local.z * 3.0) * 1.6);
	vec3 base = mix(color_a.rgb, color_b.rgb, bands);
	float facing = abs(dot(NORMAL, VIEW));
	float rim = pow(max(1.0 - facing, 0.0), 2.5);
	ALBEDO = base * (0.18 + 0.62 * facing) + color_a.rgb * rim * 1.8;
}
