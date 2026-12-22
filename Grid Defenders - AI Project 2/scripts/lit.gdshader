shader_type spatial;
render_mode cull_disabled;
// Things that shine: shop windows and billboards (a picture), neon and lamps (the vertex color).
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform float power = 1.0;
uniform float led = 0.0;          // 1 = a big LED screen: faint pixels, and now and then a flicker

void fragment() {
	vec3 c = texture(picture, UV).rgb * COLOR.rgb;
	if (led > 0.5) {
		vec2 g = abs(fract(UV * vec2(420.0, 280.0)) - 0.5);
		float near = 1.0 - smoothstep(0.2, 0.8, fwidth(UV.x) * 420.0);
		c *= 1.0 - 0.35 * near * smoothstep(0.3, 0.5, max(g.x, g.y));
		c *= 0.94 + 0.06 * sin(TIME * 9.0 + UV.y * 30.0);
	}
	ALBEDO = c * 0.04;
	EMISSION = c * power;
	ROUGHNESS = 0.35;
	if (!FRONT_FACING) { EMISSION *= 0.25; }
}
