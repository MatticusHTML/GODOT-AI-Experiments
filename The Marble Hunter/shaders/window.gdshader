shader_type spatial;
render_mode cull_disabled;
// Window glass with a room behind it that is not really there: each pane works out where your line of sight would hit the walls
// of a small box. UV = 0..1 over the pane, UV2 = its size in meters, COLOR r g = which room, b = lamp on.
uniform float stained = 0.0;
instance uniform float power : instance_index(1) = 1.0;
varying vec3 vt;
varying flat vec3 pick;
varying flat vec2 pane;
float h1(float n) { return fract(sin(n * 91.345) * 47453.545); }
vec2 h2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.545); }
void vertex() {
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL + vec3(0.0, 0.0, 1e-4)));
	vec3 v = VERTEX - cam;
	vt = vec3(dot(v, t), dot(v, vec3(0.0, 1.0, 0.0)), dot(v, -NORMAL));
	pick = COLOR.rgb;
	pane = max(vec2(UV2.x, 1.0 - UV2.y), vec2(0.4));      // the exporter flips V
}
void fragment() {
	float seed = floor(pick.r * 255.0) + floor(pick.g * 255.0) * 7.0;
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float on = pick.b * power;
	if (stained > 0.5) {
		vec2 g = uv * vec2(4.0, 8.0);
		float d1 = 9.0; float d2 = 9.0; vec2 id = vec2(0.0);
		for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) {
			vec2 c = floor(g) + vec2(float(i), float(j)); float d = length(c + 0.2 + 0.6 * h2(c) - g);
			if (d < d1) { d2 = d1; d1 = d; id = c; } else if (d < d2) { d2 = d; }
		}
		vec3 pal[5] = { vec3(0.9, 0.12, 0.08), vec3(0.08, 0.25, 0.95), vec3(1.0, 0.62, 0.08), vec3(0.1, 0.7, 0.3), vec3(0.55, 0.12, 0.8) };
		vec3 c = pal[int(h1(dot(id, vec2(1.0, 17.0)) + seed) * 4.99)] * smoothstep(0.03, 0.09, d2 - d1);
		ALBEDO = c * 0.25; EMISSION = c * 1.5 * on; ROUGHNESS = 0.2;
	} else {
		vec3 room = vec3(pane + vec2(0.6, 0.5), 3.0 + 2.0 * h1(seed));
		vec3 o = vec3(uv * pane + vec2(0.3, 0.3), 0.0);
		vec3 dir = normalize(vt); dir.z = max(dir.z, 0.03);
		vec3 inv = 1.0 / (dir + vec3(1e-5));
		vec3 k = max((vec3(0.0) - o) * inv, (room - o) * inv);
		float t = min(k.x, min(k.y, k.z));
		vec3 q = (o + dir * t) / room;
		vec3 wall = mix(vec3(0.86, 0.66, 0.42), vec3(0.7, 0.62, 0.55), step(0.5, h1(seed + 3.0)));
		vec3 c = wall * 0.7;
		if (t == k.y) { c = dir.y > 0.0 ? vec3(0.95, 0.85, 0.7) : vec3(0.3, 0.17, 0.1); }
		else if (t == k.z) {
			c = wall * (0.85 + 0.15 * step(0.5, fract(q.x * 9.0)));
			c = mix(c, vec3(0.22, 0.13, 0.08), step(abs(q.x - 0.7), 0.15) * step(q.y, 0.72) * step(0.45, h1(seed + 7.0)));
			c = mix(c, vec3(0.1, 0.08, 0.1) + 0.5 * vec3(h1(seed + 8.0), h1(seed + 9.0), h1(seed + 10.0)), step(abs(q.x - 0.35), 0.13) * step(abs(q.y - 0.62), 0.12));
		}
		c *= 1.0 - 0.4 * clamp(q.z, 0.0, 1.0);
		float cur = h1(seed + 23.0);
		float side = abs(uv.x - 0.5);
		float edge = 0.5 - 0.22 * cur - 0.06 * uv.y;
		vec3 cloth = mix(vec3(0.8, 0.5, 0.3), vec3(0.62, 0.22, 0.2), step(0.5, h1(seed + 25.0))) * (0.75 + 0.25 * sin(uv.x * pane.x * 40.0));
		c = mix(c, cloth * 0.7, step(edge, side) * step(cur, 0.8));
		vec3 lamp = vec3(1.0, 0.70, 0.36);
		EMISSION = c * lamp * on * 1.9;
		ALBEDO = mix(vec3(0.03, 0.045, 0.08), vec3(0.02), on);
		ROUGHNESS = 0.06; SPECULAR = 0.9; METALLIC = 0.35 * (1.0 - on);
	}
}
