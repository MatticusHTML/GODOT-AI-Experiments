shader_type spatial;
render_mode cull_disabled;
// Window glass with a room behind it that isn't really there: each pane works out where your line of sight would hit the walls,
// floor and ceiling of a small box. UV = 0..1 over the pane, UV2 = pane size in meters, COLOR r g = which room, b = lamp on.
uniform float night = 1.0;
uniform vec3 glass_tint : source_color = vec3(0.05, 0.08, 0.1);
varying vec3 vt;
varying flat vec3 pick;
varying flat vec2 pane;

void vertex() {
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 up = abs(NORMAL.y) > 0.9 ? vec3(0.0, 0.0, -1.0) : vec3(0.0, 1.0, 0.0);
	vec3 t = normalize(cross(up, NORMAL));
	vec3 b = cross(NORMAL, t);
	vec3 v = VERTEX - cam;
	vt = vec3(dot(v, t), dot(v, b), dot(v, -NORMAL));
	pick = COLOR.rgb;
	pane = max(vec2(UV2.x, 1.0 - UV2.y), vec2(0.3));      // the exporter flips V
}

float h1(float n) { return fract(sin(n * 91.345) * 47453.545); }

void fragment() {
	float seed = floor(pick.r * 255.0) + floor(pick.g * 255.0) * 7.0;
	vec3 room = vec3(pane, 3.2 + 2.6 * h1(seed));
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	vec3 o = vec3(uv * pane, 0.0);
	vec3 dir = normalize(vt);
	dir.z = max(dir.z, 0.02);
	vec3 inv = 1.0 / (dir + vec3(1e-5));
	vec3 k = max((vec3(0.0) - o) * inv, (room - o) * inv);
	float t = min(k.x, min(k.y, k.z));
	vec3 hit = o + dir * t;
	vec3 q = hit / room;
	float pal = h1(seed + 3.0);
	vec3 wall = mix(mix(vec3(0.85, 0.74, 0.58), vec3(0.6, 0.72, 0.78), step(0.55, pal)), vec3(0.82, 0.8, 0.76), step(0.8, pal));
	vec3 c = wall;
	float shade = 0.75;
	if (t == k.y) {
		c = dir.y > 0.0 ? vec3(0.92) : mix(vec3(0.36, 0.22, 0.13), vec3(0.32, 0.34, 0.38), step(0.5, h1(seed + 5.0)));
		shade = dir.y > 0.0 ? 0.95 : 0.55;
		// ceiling light
		if (dir.y > 0.0) { c += vec3(3.0) * step(abs(q.x - 0.5), 0.28) * step(abs(q.z - 0.45), 0.10); }
	} else if (t == k.z) {
		// the back wall: a door, a picture or shelves
		float w = h1(seed + 7.0);
		if (w < 0.35) { c = mix(c, vec3(0.3, 0.19, 0.12), step(abs(q.x - 0.72), 0.13) * step(q.y, 0.74)); }
		else if (w < 0.7) { c = mix(c, 0.25 + 0.7 * vec3(h1(seed + 8.0), h1(seed + 9.0), h1(seed + 10.0)), step(abs(q.x - 0.4), 0.2) * step(abs(q.y - 0.6), 0.14)); }
		else {
			float sh = step(0.12, fract(q.y * 5.0));
			c = mix(c, 0.2 + 0.6 * vec3(h1(floor(q.x * 22.0) + seed), h1(floor(q.x * 22.0) + seed + 2.0), h1(floor(q.x * 22.0) + seed + 4.0)), sh * step(abs(q.x - 0.5), 0.36) * step(q.y, 0.8));
		}
		shade = 0.85;
	} else { shade = 0.62; }
	// a dark table or bed near the window, and sometimes someone standing there
	float tz = 1.3 + h1(seed + 12.0);
	vec3 fp = o + dir * (tz / dir.z);
	if (tz / dir.z < t) {
		float ty = 0.75;
		float x0 = h1(seed + 13.0) * 0.5;
		if (fp.y < ty && fp.x > x0 * room.x && fp.x < (x0 + 0.45) * room.x) { c = vec3(0.16, 0.11, 0.08) * (0.6 + fp.y); shade = 0.8; }
		if (h1(seed + 17.0) > 0.86) {
			float px = (0.3 + 0.5 * h1(seed + 19.0)) * room.x;
			float body = step(abs(fp.x - px), 0.24 - 0.05 * step(1.35, fp.y)) * step(fp.y, 1.45) + step(length(fp.xy - vec2(px, 1.62)), 0.14);
			c = mix(c, vec3(0.05, 0.05, 0.07), clamp(body, 0.0, 1.0));
		}
	}
	shade *= 1.0 - 0.45 * clamp(q.z, 0.0, 1.0);
	vec3 lamp = mix(vec3(1.0, 0.66, 0.34), vec3(0.8, 0.92, 1.0), step(0.66, h1(seed + 21.0)));
	float cur = h1(seed + 23.0);
	// curtains at the sides, or blinds pulled part of the way down
	float cover = 0.0;
	if (cur < 0.35) { cover = step(0.5 - 0.5 * cur, abs(uv.x - 0.5)); }
	else if (cur < 0.55) { cover = step(1.0 - (cur - 0.35) * 3.6, uv.y); }
	vec3 cloth = mix(vec3(0.8, 0.72, 0.6), vec3(0.5, 0.35, 0.3), h1(seed + 25.0)) * (0.8 + 0.2 * sin((cur < 0.35 ? UV.x * pane.x * 38.0 : UV.y * pane.y * 50.0)));
	vec3 inside = mix(c * shade, cloth * 0.55, cover);
	float blur = smoothstep(0.15, 0.6, fwidth(UV.x) * 2.0 + fwidth(UV.y) * 2.0);
	inside = mix(inside, vec3(0.55, 0.5, 0.44), blur);
	// about half the rooms with a lamp are in use, each at its own brightness
	float on = pick.b * step(0.38, h1(seed + 31.0)) * mix(0.45, 1.0, h1(seed + 33.0));
	EMISSION = inside * lamp * on * 0.95 * night + inside * 0.018;
	ALBEDO = glass_tint * (1.0 - on * 0.6);
	ROUGHNESS = 0.045;
	SPECULAR = 0.85;
	METALLIC = 0.35 * (1.0 - on * 0.5);
	if (!FRONT_FACING) { ALBEDO = vec3(0.04); }
}
