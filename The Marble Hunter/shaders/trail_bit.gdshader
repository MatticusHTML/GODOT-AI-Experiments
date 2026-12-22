shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// The little things that fly off a boosting marble. 0 drop, 1 ember, 2 star, 3 bubble, 4 spark, 5 petal, 6 sprinkle, 7 glitter, 8 dizzy star
uniform int shape = 0;
varying flat float rnd;
void vertex() {
	rnd = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	float s = length(MODEL_MATRIX[0].xyz), a = INSTANCE_CUSTOM.x;
	mat4 bb = mat4(normalize(INV_VIEW_MATRIX[0]) * s, normalize(INV_VIEW_MATRIX[1]) * s, normalize(INV_VIEW_MATRIX[2]) * s, MODEL_MATRIX[3]);
	bb = bb * mat4(vec4(cos(a), -sin(a), 0.0, 0.0), vec4(sin(a), cos(a), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
}
float star(vec2 p, float k) { float a = atan(p.x, p.y) / 6.28318 * 5.0; a = abs(fract(a) - 0.5) * 2.0; return length(p) - mix(k, 0.92, a * a); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); vec3 c = COLOR.rgb; float a = 0.0, g = 1.4;
	if (shape == 0) { a = smoothstep(0.9, 0.5, r) * 0.8; c = mix(c, vec3(1.0), smoothstep(0.35, 0.1, length(p - vec2(-0.25, -0.3)))); }
	else if (shape == 1) { a = pow(max(1.0 - r, 0.0), 1.3); c = mix(c, vec3(1.0, 0.95, 0.6), smoothstep(0.45, 0.0, r)); g = 3.0; }
	else if (shape == 2 || shape == 8) { a = smoothstep(0.06, -0.02, star(p, 0.36)); c = mix(c, vec3(1.0), 0.35); g = 2.0; }
	else if (shape == 3) { a = smoothstep(0.95, 0.88, r) * mix(0.22, 1.0, smoothstep(0.62, 0.86, r)); a = max(a, smoothstep(0.2, 0.12, length(p - vec2(-0.35, -0.4)))); g = 1.3; }
	else if (shape == 4) { float z = abs(p.x - 0.32 * sign(sin(p.y * 7.0 + rnd * 6.0)) * (1.0 - abs(p.y))); a = smoothstep(0.17, 0.03, z) * smoothstep(1.0, 0.8, abs(p.y)); c = mix(c, vec3(1.0), 0.4); g = 3.2; }
	else if (shape == 5) { vec2 q = p; q.x *= 1.55; q.y += 0.15; float e = length(q * vec2(1.0, 0.85)) - 0.78 + 0.3 * max(p.y - 0.4, 0.0) * smoothstep(0.35, 0.0, abs(p.x)) * 3.0; a = smoothstep(0.05, -0.03, e); c = mix(c, vec3(1.0, 0.96, 0.97), smoothstep(-0.2, 0.8, p.y) * 0.6); g = 1.0; }
	else if (shape == 6) { float d = length(vec2(p.x, max(abs(p.y) - 0.55, 0.0))) - 0.3; a = smoothstep(0.05, -0.02, d); vec3 s[5] = { vec3(1.0, 0.25, 0.5), vec3(1.0, 0.85, 0.2), vec3(0.25, 0.8, 1.0), vec3(0.5, 0.95, 0.35), vec3(1.0) }; c = s[int(rnd * 4.99)] * (0.75 + 0.35 * smoothstep(0.3, -0.3, p.x)); g = 1.0; }
	else { float s = max(0.0, 1.0 - abs(p.x) * 7.0) * (1.0 - abs(p.y)) + max(0.0, 1.0 - abs(p.y) * 7.0) * (1.0 - abs(p.x)); a = clamp(s + pow(max(1.0 - r * 1.8, 0.0), 2.0), 0.0, 1.0) * (0.55 + 0.45 * sin(TIME * 24.0 + rnd * 60.0)); g = 2.6; }
	ALBEDO = c * g; ALPHA = clamp(a, 0.0, 1.0) * COLOR.a;
}
