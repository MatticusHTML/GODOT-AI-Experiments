shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
// A flickering boost flame on a cone: white-hot at the pipe, its own color toward the tip.

uniform vec4 color : source_color = vec4(0.0, 0.9, 1.0, 1.0);

varying float up;

void vertex() {
	up = clamp(1.0 - UV.y * 2.0, 0.0, 1.0);
	float t = TIME * 19.0 + MODEL_MATRIX[3].x * 7.0;
	VERTEX.xz *= 0.82 + 0.3 * sin(t + VERTEX.y * 6.0);
	VERTEX.x += sin(t * 0.7 + VERTEX.y * 4.0) * 0.06;
}

void fragment() {
	float soft = pow(max(abs(dot(NORMAL, VIEW)), 0.0001), 1.1);
	vec3 tone = mix(vec3(1.6), color.rgb * 2.6, smoothstep(0.05, 0.45, up));
	ALBEDO = tone * soft * (1.0 - up * 0.8);
}
