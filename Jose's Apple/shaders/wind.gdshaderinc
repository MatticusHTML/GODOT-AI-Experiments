// The same sway is worked out in scripts/orchard.gd (sway) so the apples stay on their twigs.
global uniform float wind_time;
global uniform float wind_gust;
global uniform float tree_shake;

vec3 tree_sway(vec3 p, vec3 root) {
	vec3 q = p - root;
	float w = smoothstep(0.7, 3.8, q.y) + 0.35 * smoothstep(0.5, 1.8, length(q.xz)) * smoothstep(0.7, 1.3, q.y);
	float t = wind_time;
	float a = sin(t * 1.15 + p.x * 0.7 + p.z * 0.4) * 0.6 + sin(t * 2.4 + q.y * 1.4 + p.z * 1.1) * 0.35;
	float b = sin(t * 0.95 + p.z * 0.8 + 1.7) * 0.5 + sin(t * 2.9 + p.x * 1.3) * 0.3;
	vec3 o = vec3(a, -0.25 * abs(a), b * 0.7) * 0.034 * wind_gust * w;
	o += vec3(sin(t * 31.0 + q.y * 2.0), sin(t * 37.0 + p.x * 3.0) * 0.5, cos(t * 29.0 + p.z * 2.0)) * 0.022 * tree_shake * w;
	return o;
}
