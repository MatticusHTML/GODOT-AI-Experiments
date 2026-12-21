shader_type spatial;
// Mission 1 Earth test: eight ground textures (grass, crop, soil, forest floor, rock, sand, snow, paving) blended by the
// weights each terrain vertex carries in CUSTOM0 (layers 0-3) and CUSTOM1 (layers 4-7). Flat ground samples from above;
// rock also samples from the sides, so cliffs don't smear. Each texture is mixed with itself at a second, larger scale
// so the repeats don't show from the air. COLOR is a soft tint (the patchwork of fields, lighter grass up high).

uniform sampler2DArray albedo_layers : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_layers : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rough_layers : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float layer_scale[8];
uniform float tint_amount = 0.55;

varying vec4 w0;
varying vec4 w1;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	w0 = CUSTOM0;
	w1 = CUSTOM1;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec4 top(int layer, vec2 uv, out vec3 n, out float r) {
	vec4 a = texture(albedo_layers, vec3(uv, float(layer)));
	vec4 b = texture(albedo_layers, vec3(uv * 0.27 + vec2(0.37, 0.71), float(layer)));
	n = texture(normal_layers, vec3(uv, float(layer))).xyz * 2.0 - 1.0;
	r = texture(rough_layers, vec3(uv, float(layer))).r;
	return mix(a, b, 0.4);
}

void fragment() {
	float w[8] = {w0.x, w0.y, w0.z, w0.w, w1.x, w1.y, w1.z, w1.w};
	float total = 0.0;
	for (int i = 0; i < 8; i++) { total += w[i]; }
	total = max(total, 0.0001);
	vec3 alb = vec3(0.0);
	vec3 nrm = vec3(0.0);
	float rough = 0.0;
	vec3 bl = pow(abs(wnrm), vec3(4.0));
	bl /= (bl.x + bl.y + bl.z);
	for (int i = 0; i < 8; i++) {
		float k = w[i] / total;
		if (k < 0.01) { continue; }
		float s = layer_scale[i];
		vec3 n; float r;
		vec4 c = top(i, wpos.xz * s, n, r);
		vec3 wn = normalize(vec3(n.x, n.z, n.y));          // tangent space (x, y, z) -> world, seen from above
		if (i == 4 && bl.y < 0.97) {
			// rock: blend in the side projections on steep ground
			vec3 nx; float rx; vec4 cx = top(i, wpos.zy * s, nx, rx);
			vec3 nz; float rz; vec4 cz = top(i, wpos.xy * s, nz, rz);
			c = cx * bl.x + c * bl.y + cz * bl.z;
			r = rx * bl.x + r * bl.y + rz * bl.z;
			wn = normalize(vec3(nx.z, nx.y, nx.x) * bl.x + wn * bl.y + vec3(nz.x, nz.y, nz.z) * bl.z);
		}
		alb += c.rgb * k;
		nrm += wn * k;
		rough += r * k;
	}
	// a big, slow variation so fields and hillsides aren't one flat shade
	float macro = sin(wpos.x * 0.013 + sin(wpos.z * 0.009) * 2.0) * sin(wpos.z * 0.011 - wpos.x * 0.004);
	vec3 tint = mix(vec3(1.0), COLOR.rgb * 2.0, tint_amount);
	ALBEDO = alb * tint * (1.0 + macro * 0.08);
	// whiteout blend of the texture normal onto the ground's own normal
	vec3 g = normalize(wnrm);
	vec3 tn = normalize(nrm);
	vec3 world_n = normalize(vec3(g.x + tn.x, g.y * max(tn.y, 0.3), g.z + tn.z));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = 0.0;
}
