shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix, shadows_disabled;
// Darkens everything your team cannot see right now.
// It looks up every pixel on a small map ("seen") that is white where somebody is looking.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D seen : filter_linear, repeat_disable;
uniform vec4 area = vec4(-8.0, -8.0, 40.0, 38.0); // x, z, width, depth of that map in meters
uniform vec4 dark : source_color = vec4(0.02, 0.035, 0.08, 1.0);
uniform float strength = 0.46;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV, d) * 2.0 - 1.0;
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 w = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	vec2 uv = (w.xz - area.xy) / area.zw;
	vec2 px = vec2(1.2 / 512.0);
	float s = 0.0;
	s += texture(seen, uv).r * 0.4;
	s += texture(seen, uv + px * vec2(1.0, 0.0)).r * 0.15;
	s += texture(seen, uv - px * vec2(1.0, 0.0)).r * 0.15;
	s += texture(seen, uv + px * vec2(0.0, 1.0)).r * 0.15;
	s += texture(seen, uv - px * vec2(0.0, 1.0)).r * 0.15;
	ALBEDO = dark.rgb;
	ALPHA = strength * (1.0 - clamp(s, 0.0, 1.0));
}
