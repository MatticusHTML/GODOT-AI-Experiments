shader_type spatial;
// TOON / CEL SHADING. The light is cut into a few flat bands instead of a smooth gradient, plus a rim glow on the edges.
// Pair it with style_outline.gdshader (set it as this material's Next Pass) for black outlines.
// bands: how many steps of light.  shade_floor is handled by ambient light, so set the world's ambient low for strong contrast.

uniform vec4 albedo : source_color = vec4(1.0);
uniform int bands = 3;
uniform float rim_amount = 0.25;
uniform float rim_power = 3.0;
uniform vec4 rim_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float spec_size = 0.0;   // 0 = no highlight, ~0.05 = small cartoon glint

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	EMISSION += rim_color.rgb * rim * rim_amount;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float stepped = ndl > 0.0 ? ceil(ndl * float(bands)) / float(bands) : 0.0;
	DIFFUSE_LIGHT += LIGHT_COLOR * stepped / PI;
	if (spec_size > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
		float s = step(1.0 - spec_size, dot(NORMAL, h)) * step(0.01, ndl);
		SPECULAR_LIGHT += LIGHT_COLOR * s * 0.8 / PI;
	}
}
