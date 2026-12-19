shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// A synthwave sun: a gradient disc with horizontal slits that get thicker toward the bottom. Always faces the camera.

uniform vec4 top_color : source_color = vec4(1.0, 0.9, 0.3, 1.0);
uniform vec4 bottom_color : source_color = vec4(1.0, 0.2, 0.6, 1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	if (d > 1.0) {
		discard;
	}
	float y = UV.y;
	if (y > 0.5 && fract(y * 14.0) < (y - 0.5) * 1.6) {
		discard;
	}
	ALBEDO = mix(top_color.rgb, bottom_color.rgb, smoothstep(0.1, 0.9, y)) * 1.6;
}
