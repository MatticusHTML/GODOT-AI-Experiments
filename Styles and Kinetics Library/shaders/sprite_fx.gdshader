shader_type canvas_item;
// SPRITE EFFECT PACK. Put it on any Sprite2D / TextureRect / AnimatedSprite2D. Pick the effect with `mode`.
// To reuse one effect, copy just that branch of fragment() into your own shader.
//
//   0 outline      1 hit flash      2 dissolve      3 hologram      4 palette swap
//   5 jelly wave   6 mosaic         7 glitch        8 shine sweep
//
// Tip: sprites need a few transparent pixels of padding around them, or outlines and waves get clipped.

uniform int mode = 0;
uniform float flash = 0.0;            // 1: white flash amount
uniform float progress = 0.0;         // 2: 0 = solid, 1 = gone
uniform vec4 outline_color : source_color = vec4(1.0, 0.9, 0.2, 1.0);   // 0
uniform vec3 pal0 : source_color = vec3(0.1, 0.06, 0.2);                // 4
uniform vec3 pal1 : source_color = vec3(0.3, 0.2, 0.6);
uniform vec3 pal2 : source_color = vec3(0.5, 0.4, 0.9);
uniform vec3 pal3 : source_color = vec3(0.8, 0.75, 1.0);
uniform float mosaic = 1.0;           // 6: pixel block size in texels
uniform float glitch = 0.0;           // 7: 0..1 intensity
uniform float shine = -1.0;           // 8: position of the sweep, -0.5 .. 1.5

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec2 uv = UV;
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 c = texture(TEXTURE, uv);

	if (mode == 0) {
		float a = 0.0;
		for (int i = 0; i < 8; i++) {
			float ang = float(i) * 0.785398;
			a = max(a, texture(TEXTURE, uv + vec2(cos(ang), sin(ang)) * px * 1.0).a);
		}
		float pulse = 0.65 + 0.35 * sin(TIME * 5.0);
		if (c.a < 0.1 && a > 0.5) {
			c = vec4(outline_color.rgb * (0.7 + 0.5 * pulse), 1.0);
		}
	} else if (mode == 1) {
		c.rgb = mix(c.rgb, vec3(1.0), flash);
	} else if (mode == 2) {
		float n = vnoise(uv * 9.0) * 0.7 + vnoise(uv * 21.0) * 0.3;
		float t = progress * 1.25 - 0.12;
		if (n < t) {
			c.a = 0.0;
		} else if (n < t + 0.09) {
			c.rgb = mix(vec3(1.0, 0.4, 0.1), vec3(1.0, 0.9, 0.4), (n - t) / 0.09) * 2.0;
		}
	} else if (mode == 3) {
		float shift = step(0.985, hash(vec2(floor(uv.y * 40.0), floor(TIME * 9.0)))) * 0.05;
		c = texture(TEXTURE, uv + vec2(shift, 0.0));
		float l = luma(c.rgb);
		float scan = 0.55 + 0.45 * sin(uv.y / px.y * 3.14159 + TIME * 4.0);
		float flick = 0.85 + 0.15 * sin(TIME * 43.0);
		c.rgb = vec3(0.25, 0.9, 1.0) * (0.35 + l * 1.1) * scan * flick;
		c.a *= 0.8;
	} else if (mode == 4) {
		float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
		if (sat > 0.15 && c.a > 0.1) {
			float l = luma(c.rgb);
			vec3 col = pal3;
			if (l < 0.28) {
				col = pal0;
			} else if (l < 0.46) {
				col = pal1;
			} else if (l < 0.68) {
				col = pal2;
			}
			c.rgb = col;
		}
	} else if (mode == 5) {
		vec2 u = uv;
		u.x += sin(uv.y * 14.0 + TIME * 6.0) * 0.035;
		u.y += sin(uv.x * 11.0 + TIME * 5.0) * 0.025;
		c = texture(TEXTURE, u);
	} else if (mode == 6) {
		vec2 grid = 1.0 / (px * max(mosaic, 1.0));
		c = texture(TEXTURE, (floor(uv * grid) + 0.5) / grid);
	} else if (mode == 7) {
		float slice = floor(uv.y * 18.0);
		float r = hash(vec2(slice, floor(TIME * 14.0)));
		float off = (r - 0.5) * 0.22 * glitch * step(0.55, r);
		float split = 0.04 * glitch;
		vec4 cr = texture(TEXTURE, uv + vec2(off + split, 0.0));
		vec4 cg = texture(TEXTURE, uv + vec2(off, 0.0));
		vec4 cb = texture(TEXTURE, uv + vec2(off - split, 0.0));
		c = vec4(cr.r, cg.g, cb.b, max(cr.a, max(cg.a, cb.a)));
	} else if (mode == 8) {
		float d = uv.x + uv.y * 0.6;
		float band = smoothstep(0.1, 0.0, abs(d - shine));
		c.rgb += vec3(1.0, 0.95, 0.8) * band * 0.9 * c.a;
	}
	COLOR = c;
}
