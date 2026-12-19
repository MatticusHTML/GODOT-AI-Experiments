shader_type canvas_item;
// FULL-SCREEN LOOKS. One shader, many looks, chosen with `mode`. Put it on a SubViewportContainer (the container shows
// your 3D SubViewport, and this shader re-colors what it shows) or on a ColorRect that reads the screen.
//
//   0 off          1 palette + dither (pixel art)   2 palette (Game Boy)    3 retro CRT
//   4 sketch       5 paper cut                       6 halftone comic        7 blueprint
//   8 retro console: color_levels (15-bit color = 32) with dither, optional n64_blur (3-point-filter-style softness)
//
// For the chunky pixel look, ALSO render the SubViewport small (SubViewportContainer.stretch_shrink = 4) and show it
// with nearest-neighbour filtering. The palette array below is what limits the colors.

uniform int mode = 0;
uniform vec3 palette[16];
uniform int palette_size = 16;
uniform float dither_amount = 0.35;
uniform vec3 paper : source_color = vec3(0.96, 0.93, 0.84);
uniform vec3 ink : source_color = vec3(0.12, 0.1, 0.16);
uniform float color_levels = 32.0;   // 8: shades per channel, 32 = 15-bit like a PS1; 0 = off
uniform float n64_blur = 0.0;        // 8: 1.0 = soften like the N64's texture filter

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	return BAYER[y * 4 + x] / 16.0 - 0.5;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 nearest_palette(vec3 c) {
	vec3 best = palette[0];
	float bd = 1e9;
	for (int i = 0; i < 16; i++) {
		if (i >= palette_size) {
			break;
		}
		vec3 d = c - palette[i];
		float dd = dot(d, d);
		if (dd < bd) {
			bd = dd;
			best = palette[i];
		}
	}
	return best;
}

// TEXTURE cannot be passed into helper functions in canvas shaders, so sampling is done with small macros
// and the helpers below only do math on values that were already sampled.
#define TEX(u) texture(TEXTURE, (u)).rgb
#define S(o) texture(TEXTURE, uv + px * (o)).rgb
#define EDGE_LUMA(k) sobel(luma(S(vec2(-(k), -(k)))), luma(S(vec2(0.0, -(k)))), luma(S(vec2((k), -(k)))), luma(S(vec2(-(k), 0.0))), luma(S(vec2((k), 0.0))), luma(S(vec2(-(k), (k)))), luma(S(vec2(0.0, (k)))), luma(S(vec2((k), (k)))))
#define EDGE_COLOR(k) edge_col(c, S(vec2((k), 0.0)), S(vec2(0.0, (k))), S(vec2(-(k), 0.0)), S(vec2(0.0, -(k))))

// Sobel edge strength from eight already-sampled luma values.
float sobel(float tl, float tc, float tr, float ml, float mr, float bl, float bc, float br) {
	float gx = -tl - 2.0 * ml - bl + tr + 2.0 * mr + br;
	float gy = -tl - 2.0 * tc - tr + bl + 2.0 * bc + br;
	return sqrt(gx * gx + gy * gy);
}

// Edge strength from COLOR differences (catches edges between two colors of equal brightness).
float edge_col(vec3 c, vec3 a, vec3 b, vec3 d, vec3 e) {
	return length(c - a) + length(c - b) + length(c - d) + length(c - e);
}

void fragment() {
	vec2 uv = UV;
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 c = TEX(uv);
	vec3 outc = c;
	vec2 fc = FRAGCOORD.xy;

	if (mode == 1 || mode == 2) {
		vec2 cell = floor(uv / px);
		vec3 base = mode == 2 ? pow(c, vec3(1.7)) : c;   // Game Boy: darken the mids so all four greens get used
		vec3 d = base + vec3(bayer(cell) * dither_amount * 0.5);
		outc = nearest_palette(clamp(d, 0.0, 1.0));
	} else if (mode == 3) {
		vec2 cc = uv - 0.5;
		float r2 = dot(cc, cc);
		vec2 u = 0.5 + cc * (1.0 + 0.16 * r2);
		if (u.x < 0.0 || u.x > 1.0 || u.y < 0.0 || u.y > 1.0) {
			outc = vec3(0.0);
		} else {
			float ca = 0.0018 + r2 * 0.004;
			vec3 col;
			col.r = TEX(u + vec2(ca, 0.0)).r;
			col.g = TEX(u).g;
			col.b = TEX(u - vec2(ca, 0.0)).b;
			// soft bloom: average of neighbours added on top
			vec3 bloom = (TEX(u + px * vec2(3.0, 0.0)) + TEX(u - px * vec2(3.0, 0.0)) + TEX(u + px * vec2(0.0, 3.0)) + TEX(u - px * vec2(0.0, 3.0))) * 0.25;
			col += max(bloom - 0.55, 0.0) * 0.6;
			float lines = 0.8 + 0.2 * sin(u.y / px.y * 3.14159);
			float tri = mod(floor(fc.x), 3.0);
			vec3 mask = vec3(0.82) + 0.18 * vec3(tri == 0.0 ? 1.0 : 0.0, tri == 1.0 ? 1.0 : 0.0, tri == 2.0 ? 1.0 : 0.0);
			col *= lines * mask * 1.18;
			col *= 1.0 + 0.025 * sin(TIME * 70.0);
			col *= smoothstep(0.85, 0.25, length(cc * vec2(1.0, 1.15)));
			outc = col;
		}
	} else if (mode == 4) {
		float e = EDGE_LUMA(1.0) + EDGE_COLOR(1.0) * 0.5;
		float line = smoothstep(0.12, 0.45, e);
		float l = luma(c);
		float dark = 1.0 - l;
		float h = 0.0;
		float diag = (fc.x + fc.y) / 5.0;
		float diag2 = (fc.x - fc.y) / 5.0;
		if (dark > 0.30) { h = max(h, step(0.55, fract(diag))); }
		if (dark > 0.50) { h = max(h, step(0.55, fract(diag2))); }
		if (dark > 0.70) { h = max(h, step(0.55, fract(fc.y / 4.0))); }
		float grain = hash(floor(fc * 0.7)) * 0.07;
		vec3 base = paper - grain;
		// a faint wash of the original colour, like a colored pencil under the ink
		base = mix(base, c * 0.9 + 0.1, 0.18);
		outc = mix(base, ink, max(line, h * 0.8));
	} else if (mode == 5) {
		vec3 q = floor(c * 5.0 + 0.5) / 5.0;
		float e = EDGE_COLOR(1.5);
		float cut = smoothstep(0.2, 0.5, e);
		float fiber = hash(floor(fc * 0.5)) * 0.06 + hash(floor(fc * vec2(0.08, 1.3))) * 0.05;
		vec3 body = q * (0.94 + fiber) + vec3(0.02);
		// bright cut edge, like a pale paper edge catching light
		outc = mix(body, vec3(1.0, 0.97, 0.9), cut * 0.9);
		// soft shadow under the layers: darken near edges slightly on one side
		float sh = edge_col(S(vec2(-4.0, 4.0)), S(vec2(-1.0, 4.0)), S(vec2(-4.0, 7.0)), S(vec2(-7.0, 4.0)), S(vec2(-4.0, 1.0)));
		outc *= 1.0 - smoothstep(0.3, 1.0, sh) * 0.18 * (1.0 - cut);
	} else if (mode == 6) {
		float l = luma(c);
		vec3 flat_col = c / max(l, 0.25);
		flat_col = clamp(flat_col * 0.82, 0.0, 1.0);
		float ca = 0.2588;
		float sa = 0.9659;
		vec2 g = vec2(fc.x * ca - fc.y * sa, fc.x * sa + fc.y * ca) / 7.0;
		vec2 f = fract(g) - 0.5;
		float r = (1.0 - l) * 0.78;
		float dots = smoothstep(r, r - 0.12, length(f));
		vec3 shaded = mix(flat_col, flat_col * 0.32, dots * step(0.05, 1.0 - l));
		float e = EDGE_LUMA(1.0) + EDGE_COLOR(1.0) * 0.6;
		float line = smoothstep(0.25, 0.6, e);
		outc = mix(shaded, vec3(0.05, 0.02, 0.08), line);
	} else if (mode == 8) {
		vec3 col = c;
		if (n64_blur > 0.5) {
			col = (TEX(uv + px * vec2(0.5, 0.5)) + TEX(uv + px * vec2(-0.5, 0.5)) + TEX(uv + px * vec2(0.5, -0.5)) + TEX(uv + px * vec2(-0.5, -0.5))) * 0.25;
		}
		if (color_levels > 1.0) {
			vec2 cell = floor(uv / px);
			col = floor(col * (color_levels - 1.0) + 0.5 + bayer(cell) * dither_amount) / (color_levels - 1.0);
		}
		outc = clamp(col, 0.0, 1.0);
	} else if (mode == 7) {
		float e = EDGE_LUMA(1.0) + EDGE_COLOR(1.0) * 0.5;
		float line = smoothstep(0.08, 0.3, e);
		vec3 bg = vec3(0.04, 0.17, 0.42);
		vec2 g = fc / 28.0;
		vec2 gf = abs(fract(g) - 0.5);
		float grid = smoothstep(0.47, 0.5, max(gf.x, gf.y)) * 0.25;
		float l = luma(c);
		vec3 col = bg + vec3(0.08, 0.2, 0.35) * l + vec3(0.4, 0.7, 1.0) * grid;
		outc = mix(col, vec3(0.85, 0.95, 1.0), line);
	}
	COLOR = vec4(outc, 1.0);
}
