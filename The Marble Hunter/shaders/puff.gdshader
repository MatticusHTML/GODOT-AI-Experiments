shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Dust: one of four painted puffs, always turned to the camera.
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
varying flat vec2 cell;
varying float cam_d;
void vertex() {
	int id = INSTANCE_ID % 4;
	cell = vec2(float(id % 2), float(id / 2)) * 0.5;
	float s = length(MODEL_MATRIX[0].xyz), a = INSTANCE_CUSTOM.x;
	mat4 bb = mat4(normalize(INV_VIEW_MATRIX[0]) * s, normalize(INV_VIEW_MATRIX[1]) * s, normalize(INV_VIEW_MATRIX[2]) * s, MODEL_MATRIX[3]);
	bb = bb * mat4(vec4(cos(a), -sin(a), 0.0, 0.0), vec4(sin(a), cos(a), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
	cam_d = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}
void fragment() {
	vec4 t = texture(sheet, cell + clamp(UV, vec2(0.01), vec2(0.99)) * 0.5);
	float l = dot(t.rgb, vec3(0.33));
	ALBEDO = COLOR.rgb * mix(vec3(0.16, 0.16, 0.24), vec3(0.50, 0.52, 0.68), smoothstep(0.35, 0.95, l));
	ALPHA = t.a * COLOR.a * smoothstep(1.0, 7.0, cam_d);
}
