shader_type canvas_item;
// Full-screen animated backdrops for 2D demos. Put it on a ColorRect inside a CanvasLayer (see Kit.backdrop).
// kind: 0 synthwave sunset + grid floor, 1 dusk hills + stars, 2 deep space, 3 soft studio dots, 4 dark grid (top-down)
// scroll: feed it your camera position so the backdrop drifts with parallax.

uniform int kind = 0;
uniform vec4 top_color : source_color = vec4(0.07, 0.02, 0.2, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.95, 0.25, 0.55, 1.0);
uniform vec4 accent : source_color = vec4(0.2, 0.9, 1.0, 1.0);
uniform vec2 scroll = vec2(0.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float stars(vec2 uv, float density, float size, float cut) {
	vec2 g = floor(uv * density);
	vec2 f = fract(uv * density) - 0.5;
	float h = hash(g);
	float on = step(cut, h);
	float tw = 0.6 + 0.4 * sin(TIME * (1.0 + h * 3.0) + h * 30.0);
	vec2 off = (vec2(hash(g + 3.1), hash(g + 7.7)) - 0.5) * 0.6;
	return on * smoothstep(size, 0.0, length(f - off)) * tw;
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float asp = res.x / res.y;
	vec2 p = vec2((UV.x - 0.5) * asp, UV.y);
	vec3 col = vec3(0.0);

	if (kind == 0) {
		float hz = 0.62;
		if (UV.y < hz) {
			col = mix(top_color.rgb, bottom_color.rgb, pow(UV.y / hz, 1.6));
			float sd = length(vec2(p.x, (UV.y - 0.40) * 1.0));
			float sun = smoothstep(0.19, 0.185, sd);
			if (UV.y > 0.40) {
				sun *= step((UV.y - 0.40) * 6.0, fract(UV.y * 38.0));
			}
			vec3 suncol = mix(vec3(1.0, 0.9, 0.3), vec3(1.0, 0.25, 0.6), clamp((UV.y - 0.22) / 0.36, 0.0, 1.0));
			col = mix(col, suncol, sun);
			col += stars(vec2(p.x + scroll.x * 0.00005, UV.y) , 60.0, 0.12, 0.96) * (1.0 - UV.y / hz);
		} else {
			float d = UV.y - hz;
			float z = 0.06 / max(d, 0.001);
			col = mix(vec3(0.02, 0.0, 0.08), top_color.rgb * 0.8, smoothstep(0.0, 0.25, d));
			float gx = abs(fract(p.x * z * 3.0 + scroll.x * 0.0006) - 0.5);
			float gz = abs(fract(z * 0.7 - TIME * 0.6 + scroll.y * 0.0006) - 0.5);
			float w = 0.02 + d * 0.05;
			float line = max(smoothstep(0.5 - w * z * 4.0, 0.5, gx * 1.0 + 0.0) * 0.0, 0.0);
			float lx = smoothstep(0.5 - clamp(z * 0.03, 0.01, 0.2), 0.5, gx);
			float lz = smoothstep(0.5 - clamp(z * 0.03, 0.01, 0.2), 0.5, gz);
			line = max(lx, lz);
			col += accent.rgb * line * (0.25 + 0.75 * smoothstep(0.0, 0.1, d)) * 0.9;
			col += bottom_color.rgb * 0.25 * exp(-d * 18.0);
		}
	} else if (kind == 1) {
		col = mix(top_color.rgb, bottom_color.rgb, pow(UV.y, 1.3));
		col += vec3(stars(vec2(p.x + scroll.x * 0.00008, UV.y), 50.0, 0.1, 0.95)) * (1.0 - UV.y) * 1.5;
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float par = 0.0004 + fi * 0.0004;
			float x = p.x * (2.0 + fi) + scroll.x * par * (2.0 + fi);
			float h = 0.66 + fi * 0.08 + 0.1 * sin(x * 1.3 + fi * 2.0) + 0.05 * sin(x * 3.1 + fi);
			float shade = 0.35 - fi * 0.1;
			vec3 hill = mix(top_color.rgb * 0.5, bottom_color.rgb * 0.3, 0.3) * shade * 2.0 + vec3(0.0, 0.0, 0.02);
			col = mix(col, hill, step(h, UV.y));
		}
	} else if (kind == 2) {
		col = mix(top_color.rgb, bottom_color.rgb, UV.y);
		float n = vnoise(vec2(p.x * 2.0 + scroll.x * 0.0001, UV.y * 2.0 + TIME * 0.01)) * 0.6 + vnoise(vec2(p.x * 5.0 - scroll.x * 0.0002, UV.y * 5.0)) * 0.4;
		col += accent.rgb * pow(n, 3.0) * 0.35;
		col += vec3(stars(vec2(p.x + scroll.x * 0.00004, UV.y + scroll.y * 0.00004), 40.0, 0.1, 0.92));
		col += vec3(stars(vec2(p.x + scroll.x * 0.0001, UV.y + scroll.y * 0.0001) + 7.0, 22.0, 0.14, 0.94)) * 1.2;
	} else if (kind == 3) {
		col = mix(top_color.rgb, bottom_color.rgb, UV.y);
		vec2 g = (p + vec2(0.0, 0.0)) * 22.0 + scroll * 0.01;
		vec2 f = fract(g) - 0.5;
		col += accent.rgb * smoothstep(0.08, 0.0, length(f)) * 0.07;
	} else {
		col = mix(top_color.rgb, bottom_color.rgb, UV.y);
		vec2 g = vec2(p.x * 14.0, UV.y * 14.0) + scroll * 0.0125;
		vec2 f = abs(fract(g) - 0.5);
		float l = smoothstep(0.47, 0.5, max(f.x, f.y));
		col += accent.rgb * l * 0.12;
	}
	float vig = smoothstep(1.2, 0.3, length(vec2(p.x * 0.9, UV.y - 0.5)));
	col *= mix(0.75, 1.0, vig);
	COLOR = vec4(col, 1.0);
}
