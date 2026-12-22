shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Smoke, dust and fireballs: one of four painted puffs, turned to the camera. fire = 1 colors it by brightness, white-hot to red.
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform float fire = 0.0;
uniform vec3 light_side : source_color = vec3(1.1, 0.86, 0.68);
uniform vec3 dark_side : source_color = vec3(0.42, 0.40, 0.50);
varying flat vec2 cell;
varying float cam_d;

void vertex() {
	float r = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.7, 45.1))) * 437.5) * 4.0;
	int id = INSTANCE_ID % 4;
	cell = vec2(float(id % 2), float(id / 2)) * 0.5;
	float s = length(MODEL_MATRIX[0].xyz);
	float a = INSTANCE_CUSTOM.x;
	mat4 bb = mat4(normalize(INV_VIEW_MATRIX[0]) * s, normalize(INV_VIEW_MATRIX[1]) * s, normalize(INV_VIEW_MATRIX[2]) * s, MODEL_MATRIX[3]);
	bb = bb * mat4(vec4(cos(a), -sin(a), 0.0, 0.0), vec4(sin(a), cos(a), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
	cam_d = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	vec4 t = texture(sheet, cell + clamp(UV, vec2(0.01), vec2(0.99)) * 0.5);
	float l = dot(t.rgb, vec3(0.33));
	if (fire > 0.5) {
		float heat = clamp(l * 1.25 + COLOR.a * 0.5 - 0.35, 0.0, 1.0);
		ALBEDO = mix(vec3(0.5, 0.06, 0.01), vec3(2.6, 1.25, 0.35), heat) + vec3(2.0, 1.7, 1.1) * smoothstep(0.75, 1.0, heat);
		ALPHA = t.a * COLOR.a;
	} else {
		ALBEDO = COLOR.rgb * mix(dark_side, light_side, smoothstep(0.35, 0.95, l)) * 1.1;
		ALPHA = t.a * COLOR.a * smoothstep(1.0, 9.0, cam_d);
	}
}
