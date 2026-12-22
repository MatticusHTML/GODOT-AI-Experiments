shader_type spatial;
render_mode cull_back;
// Mission 1's ground: textured land plus the whole street network, drawn from the same numbers scripts/earth_city.gd uses to
// place buildings (rows of 120 m, side streets every 86 m). Drawing the streets here keeps every line and curb razor sharp.
#include "res://scripts/land.gdshaderinc"

uniform sampler2DArray albedo_layers : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // grass crop soil forest rock sand snow paving
uniform sampler2DArray normal_layers : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 zones;          // first city ends, suburbs end, second city starts, river
uniform float lamp_power = 1.0;

varying vec3 wpos;
varying vec2 ud;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xyz;
	ud = vec2(w.x - path_x(w.z), -w.z);
	w.y = base_y + textureLod(height_map, map_uv(ud), 0.0).r + VERTEX.y * 12.0;
	wpos = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

// 1 inside a band of half width h around c, smooth over one pixel
float band(float x, float c, float h, float aa) { return 1.0 - smoothstep(h - aa, h + aa, abs(x - c)); }

vec3 lay(int i, vec2 p, float s, float far) {
	vec3 a = texture(albedo_layers, vec3(p * s, float(i))).rgb;
	vec3 b = texture(albedo_layers, vec3(p.yx * s * 0.23 + 0.37, float(i))).rgb;
	return mix(a, b, 0.35 + 0.35 * far);
}

void fragment() {
	vec2 p = vec2(wpos.x, wpos.z);
	float d = ud.y, u = ud.x, au = abs(u);
	float fd = fold_d(d);
	vec4 aux = texture(aux_map, map_uv(ud));
	vec3 n = vec3(aux.r * 2.0 - 1.0, 0.0, aux.g * 2.0 - 1.0);
	n.y = sqrt(max(0.05, 1.0 - n.x * n.x - n.z * n.z));
	float h = wpos.y - base_y;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float far = smoothstep(60.0, 500.0, dist);
	float slope = 1.0 - n.y;
	float urban = clamp(1.0 - smoothstep(zones.x - 5.0, zones.x + 5.0, fd) + smoothstep(zones.z - 5.0, zones.z + 5.0, fd), 0.0, 1.0);
	float suburb = clamp((1.0 - urban) * (1.0 - smoothstep(zones.y - 5.0, zones.y + 5.0, fd)), 0.0, 1.0) * step(fd, zones.z);
	float country = 1.0 - max(urban, suburb);
	float nA = vnoise(p * 0.021), nB = vnoise(p * 0.11), nC = vnoise(p * 0.7);

	// ------------------------------------------------ wild land
	vec3 grass = lay(0, p, 0.33, far) * mix(vec3(0.72, 0.78, 0.5), vec3(1.0, 0.94, 0.62), nA);
	vec3 col = mix(grass, lay(3, p, 0.3, far) * vec3(0.8, 0.85, 0.7), smoothstep(0.52, 0.7, nA * 0.7 + nB * 0.3) * smoothstep(3.0, 14.0, h));
	vec3 tn = texture(normal_layers, vec3(p * 0.33, 0.0)).xyz * 2.0 - 1.0;
	float rough = 0.93;
	// farm fields: a patchwork of strips, each with its own crop and row direction
	vec2 cell = floor(vec2(u + floor(d / 150.0) * 37.0, d) / vec2(88.0, 150.0));
	vec2 cf = fract(vec2(u + floor(d / 150.0) * 37.0, d) / vec2(88.0, 150.0));
	float fh = hash21(cell + 3.7);
	float field = country * step(24.0, au) * (1.0 - smoothstep(0.03, 0.07, slope)) * step(-0.5, h) * step(h, 16.0) * step(0.28, fh);
	float edge = min(min(cf.x, 1.0 - cf.x) * 88.0, min(cf.y, 1.0 - cf.y) * 150.0);
	field *= smoothstep(2.4, 3.2, edge + nC);
	vec3 crop = fh < 0.5 ? lay(1, p, 0.25, far) * vec3(1.05, 0.95, 0.66) : (fh < 0.7 ? lay(2, p, 0.33, far) : (fh < 0.85 ? lay(0, p, 0.33, far) * vec3(0.62, 0.86, 0.42) : lay(1, p, 0.25, far) * vec3(1.35, 1.1, 0.5)));
	float rows = sin((fh > 0.6 ? p.x : p.y) * 3.6);
	crop *= 1.0 - 0.26 * smoothstep(-0.2, 0.9, rows) * (1.0 - smoothstep(60.0, 260.0, dist));
	col = mix(col, crop, field);
	// rock on slopes, sand at the water, a dusting of snow on top
	float rock = smoothstep(0.16, 0.34, slope + (nB - 0.5) * 0.1);
	vec3 rk = mix(lay(4, p, 0.2, far), texture(albedo_layers, vec3(wpos.zy * 0.12, 4.0)).rgb, 0.4) * vec3(1.0, 0.93, 0.84);
	col = mix(col, rk, rock);
	col = mix(col, lay(5, p, 0.4, far), (1.0 - smoothstep(-1.2, 0.4 + nB, h)) * (1.0 - step(0.9, urban) * step(-0.4, h)));
	col = mix(col, vec3(0.86, 0.9, 0.98), smoothstep(128.0, 160.0, h + nB * 26.0) * (1.0 - rock * 0.6));

	// ------------------------------------------------ streets
	float aa = max(fwidth(u), 0.02), ad = max(fwidth(d), 0.02);
	float build = max(urban, suburb) * smoothstep(-0.6, -0.2, h);
	float glow_a = 0.0;
	float puddle = 0.0;
	if (build > 0.0) {
		float half_main = urban > 0.5 ? 17.0 : 8.0;
		float first = urban > 0.5 ? 100.0 : 70.0;
		float gap = urban > 0.5 ? 86.0 : 64.0;
		float half_side = urban > 0.5 ? 5.0 : 4.0;
		float walk = urban > 0.5 ? 4.6 : 2.2;
		float edge_u = urban > 0.5 ? 462.0 : 350.0;
		float row = floor(d / 120.0);
		float cr = abs(d - round(d / 120.0) * 120.0);                 // distance to the nearest cross street
		float half_cross = urban > 0.5 ? 7.0 : 4.0;
		float k = max(0.0, round((au - first) / gap));
		float su = abs(au - (first + k * gap));                          // distance to the nearest side street
		float road = max(max(1.0 - smoothstep(half_main - aa, half_main + aa, au), 1.0 - smoothstep(half_side - aa, half_side + aa, su)),
			1.0 - smoothstep(half_cross - ad, half_cross + ad, cr)) * (1.0 - smoothstep(edge_u - 6.0, edge_u, au));
		float side = max(max(1.0 - smoothstep(half_main + walk - aa, half_main + walk + aa, au), 1.0 - smoothstep(half_side + walk - aa, half_side + walk + aa, su)),
			1.0 - smoothstep(half_cross + walk - ad, half_cross + walk + ad, cr)) * (1.0 - smoothstep(edge_u - 2.0, edge_u, au));
		// the lots between the streets
		vec2 lot = vec2(floor(au / 31.0) * sign(u), floor(d / 40.0));
		float lh = hash21(lot + 11.0);
		vec3 lots;
		if (urban > 0.5) {
			vec3 pave = texture(concrete, p * 0.21).rgb * (0.62 + 0.3 * lh);
			vec3 yard = texture(asphalt, p * 0.3).rgb * 0.9;
			float bay = step(0.93, fract(d / 2.7)) * step(0.35, fract(au / 11.0));
			yard = mix(yard, vec3(0.72), bay * 0.8 * (1.0 - far));
			lots = lh < 0.22 ? grass * 0.95 : (lh < 0.55 ? yard : pave);
			lots = mix(col, lots, 1.0 - smoothstep(edge_u - 2.0, edge_u + 14.0 + nB * 14.0, au));
		} else {
			// lawns with mowing stripes, a driveway for each 24 m plot
			vec3 lawn = lay(0, p, 0.33, far) * vec3(0.74, 0.82, 0.5) * (0.92 + 0.1 * step(0.5, fract(d / 1.6 + floor(lh * 7.0) * 0.3)));
			float plot = fract(d / 24.0) * 24.0;
			float drive = band(plot, 18.6, 1.7, ad);
			lots = mix(lawn, texture(concrete, p * 0.3).rgb * 0.85, drive);
			lots = mix(col, lots, 1.0 - smoothstep(edge_u - 2.0, edge_u + 20.0, au));
		}
		// sidewalks: paving slabs with a pale curb
		vec3 slabs = lay(7, p, 0.28, 0.0) * 0.8;
		vec2 sq = abs(fract(vec2(u, d) / 1.5) - 0.5);
		slabs *= 1.0 - 0.3 * smoothstep(0.47, 0.495, max(sq.x, sq.y)) * (1.0 - smoothstep(20.0, 90.0, dist));
		slabs *= 0.86 + 0.2 * nC;
		vec3 c2 = mix(lots, slabs, side);
		// asphalt: patches, tire tracks, cracks, oil, manholes
		vec3 asp = mix(texture(asphalt, p * 0.31).rgb, texture(asphalt, p.yx * 0.083).rgb, 0.4) * 0.62;
		float patchy = step(0.86, hash21(floor(vec2(u, d) / vec2(3.4, 9.0)) + 5.0));
		asp *= 1.0 - 0.22 * patchy;
		asp *= 0.82 + 0.34 * nB;
		float crack = 1.0 - smoothstep(0.0, 0.03, abs(vnoise(p * 0.55) - 0.5)) ;
		asp *= 1.0 - 0.35 * crack * (1.0 - smoothstep(15.0, 80.0, dist)) * step(0.45, nA);
		float lane_w = 4.6;
		// ---- paint
		float dash = step(0.5, fract(d / 9.0));
		float paint = 0.0;
		float yellow = 0.0;
		float main_only = 1.0 - smoothstep(half_main - 0.1, half_main, au);
		float in_cross = 1.0 - smoothstep(half_cross - 0.2, half_cross, cr);
		float near_cross = band(cr, half_cross + 4.6, 0.32, ad);
		if (au < half_main) {
			if (urban > 0.5) {
				// planted median, three lanes each way
				float med = 1.0 - smoothstep(1.7 - aa, 1.7 + aa, au);
				paint += (band(au, 2.3 + lane_w, 0.09, aa) + band(au, 2.3 + 2.0 * lane_w, 0.09, aa)) * dash;
				paint += band(au, half_main - 0.55, 0.09, aa);
				yellow += band(au, 2.15, 0.10, aa);
				paint = max(paint * (1.0 - step(cr, half_cross + 4.6)), near_cross * step(2.3, au) * step(0.0, u * (d - round(d / 120.0) * 120.0) * -1.0));
				yellow *= 1.0 - step(cr, half_cross + 4.0);
				float track = band(mod(au - 2.3, lane_w), 1.35, 0.3, 0.25) + band(mod(au - 2.3, lane_w), 3.25, 0.3, 0.25);
				asp *= 1.0 - 0.16 * track;
				vec3 bed = mix(vec3(0.42), grass * 0.9, 1.0 - smoothstep(1.35 - aa, 1.35 + aa, au));
				asp = mix(asp, bed, med * (1.0 - step(cr, half_cross + 4.2)));
			} else {
				yellow += (band(au, 0.16, 0.06, aa)) * (1.0 - in_cross);
				paint += band(au, half_main - 0.6, 0.07, aa) * (1.0 - in_cross);
			}
		} else if (cr < half_cross) {
			yellow += band(cr, 0.16, 0.06, ad) * step(half_side, su) * (urban > 0.5 ? 1.0 : 0.6);
			paint += band(cr, half_cross - 0.4, 0.06, ad) * step(half_side + 2.0, su) * urban;
		} else {
			paint += band(su, 0.0, 0.06, aa) * dash;
		}
		// zebra crossings where the boulevard and side streets meet the cross streets
		float zc = band(cr, half_cross + 2.2, 1.45, ad) * step(0.5, fract(u / 1.25)) * max(step(au, half_main - 0.4), step(su, half_side - 0.3));
		float zu = band(au, half_main + 2.2, 1.45, aa) * step(0.5, fract(d / 1.25)) * step(cr, half_cross - 0.4);
		paint = max(paint, max(zc, zu) * urban);
		float worn = 0.55 + 0.45 * smoothstep(0.2, 0.5, vnoise(p * 1.9));
		asp = mix(asp, vec3(0.72, 0.72, 0.68), clamp(paint, 0.0, 1.0) * worn);
		asp = mix(asp, vec3(0.75, 0.47, 0.06), clamp(yellow, 0.0, 1.0) * worn);
		vec2 mh = vec2(mod(u, 13.7) - 6.8, mod(d, 41.0) - 20.0);
		asp = mix(asp, vec3(0.07), 0.8 * (1.0 - smoothstep(0.42, 0.46, length(mh))));
		c2 = mix(c2, asp, road);
		float curb = clamp(side - road, 0.0, 1.0) * max(max(band(au, half_main + 0.16, 0.16, aa), band(su, half_side + 0.16, 0.16, aa)), band(cr, half_cross + 0.16, 0.16, ad));
		c2 = mix(c2, vec3(0.6, 0.59, 0.56), curb * 0.8);
		col = mix(col, c2, build);
		// thin water left in the low spots: the street picks up the sky and the signs
		puddle = smoothstep(0.56, 0.7, vnoise(p * 0.13 + 7.0) * 0.75 + nC * 0.25) * max(road, side * 0.5) * urban * build;
		rough = mix(rough, mix(0.72, 0.09, puddle), road * build);
		col *= 1.0 - 0.45 * puddle;
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), side * build));
		tn = mix(tn, texture(asphalt_n, p * 0.31).xyz * 2.0 - 1.0, side * build);
		tn.xy *= 1.0 - puddle * 0.95;
		// pools of light under the street lamps (every 30 m; same spots as the lamp models)
		float ld = (fract(d / 30.0 + 0.5) - 0.5) * 30.0;
		float lm = length(vec2((au - (half_main - 1.2)) , ld));
		float ls = length(vec2(su - half_side + 0.5, ld * 1.0));
		glow_a = (exp(-lm * lm / 42.0) + 0.75 * exp(-ls * ls / 30.0) * step(half_main + 10.0, au) * step(au, edge_u)) * build;
	}
	// the open highway between the towns
	float hw = country * smoothstep(-0.6, -0.2, h);
	if (hw > 0.0 && au < 14.0) {
		vec3 asp = mix(texture(asphalt, p * 0.31).rgb, texture(asphalt, p.yx * 0.083).rgb, 0.4) * (0.55 + 0.2 * nB);
		float paint = band(au, 8.0, 0.09, aa) + band(au, 4.2, 0.08, aa) * step(0.55, fract(d / 9.0));
		asp = mix(asp, vec3(0.72), clamp(paint, 0.0, 1.0) * 0.85);
		asp = mix(asp, vec3(0.75, 0.47, 0.06), band(au, 0.18, 0.07, aa));
		float r = 1.0 - smoothstep(9.2 - aa, 9.2 + aa, au);
		vec3 verge = mix(lay(2, p, 0.4, far) * 0.7, grass * 0.85, 0.55);
		col = mix(mix(col, verge, (1.0 - smoothstep(9.6, 12.0 + nC, au)) * hw), asp, r * hw);
		rough = mix(rough, 0.75, r * hw);
		float ld = (fract(d / 60.0 + 0.5) - 0.5) * 60.0;
		glow_a = max(glow_a, exp(-(pow(au - 7.5, 2.0) + ld * ld) / 46.0) * hw);
	}
	tn.xy *= (1.0 - far) * 0.9;
	n = normalize(n + vec3(tn.x, 0.0, tn.y) * 0.55);
	col = mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))), col, 0.82);
	ALBEDO = col * (0.78 + 0.44 * aux.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	AO = mix(1.0, aux.b * 0.4 + 0.6, 0.6 * (1.0 - max(urban, suburb)));
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = col * vec3(1.0, 0.62, 0.28) * glow_a * 2.3 * lamp_power;
}

void light() {
	float l = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += l * ATTENUATION * LIGHT_COLOR / PI;
	vec3 hv = normalize(VIEW + LIGHT);
	float a = max(ROUGHNESS * ROUGHNESS, 0.004);
	float nh = max(dot(NORMAL, hv), 0.0);
	float dd = nh * nh * (a * a - 1.0) + 1.0;
	SPECULAR_LIGHT += min(a * a / (PI * dd * dd), 60.0) * 0.012 * l * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
}
