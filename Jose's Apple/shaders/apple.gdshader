shader_type spatial;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec3 tint = vec3(1.0);
instance uniform float turn = 0.0;

void fragment() {
	vec4 c = texture(albedo_tex, UV + vec2(turn, 0.0));
	ALBEDO = c.rgb * tint;
	ROUGHNESS = c.a;
	SPECULAR = 0.55;
	CLEARCOAT = 0.7;
	CLEARCOAT_ROUGHNESS = 0.12;
	RIM = 0.25;
	RIM_TINT = 0.6;
	BACKLIGHT = c.rgb * 0.10;
}
