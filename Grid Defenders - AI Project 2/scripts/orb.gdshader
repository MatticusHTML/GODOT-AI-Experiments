shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// Enemy shots: a ball of light with a white-hot heart and a soft colored skin. It fades out right in front of the camera.
uniform vec4 color : source_color = vec4(1.0, 0.3, 0.1, 1.0);
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float churn = 0.5 + 0.5 * sin(TIME * 21.0 + UV.x * 25.0 + UV.y * 17.0);
	ALBEDO = mix(color.rgb * 1.7, vec3(1.0) + color.rgb * 1.6, smoothstep(0.62, 0.98, f + churn * 0.06));
	ALPHA = smoothstep(0.0, 0.55, f) * smoothstep(5.0, 16.0, length(VERTEX));
}
