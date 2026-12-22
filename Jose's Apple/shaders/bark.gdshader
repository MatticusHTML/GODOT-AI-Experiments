shader_type spatial;
render_mode world_vertex_coords;
#include "wind.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying vec3 wn;
varying float young;

void vertex() {
	young = COLOR.r;
	wpos = VERTEX - NODE_POSITION_WORLD;
	wn = NORMAL;
	VERTEX += tree_sway(VERTEX, NODE_POSITION_WORLD);
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 r = texture(rough_tex, UV).rgb;
	// young twigs are smoother and redder
	c = mix(c * vec3(1.08, 1.0, 0.92), vec3(0.27, 0.15, 0.085), young * 0.75);
	// moss creeps up from the ground and sits on the shaded side
	float n = texture(rough_tex, wpos.xz * 1.3 + wpos.y * 0.6).r;
	float moss = smoothstep(0.55, 0.0, wpos.y) * 0.75 + smoothstep(0.25, 0.9, wn.y) * 0.4 + max(0.0, -wn.z) * 0.25;
	moss = smoothstep(0.55, 0.85, moss + (n - 0.6) * 0.8) * (1.0 - young);
	c = mix(c, mix(vec3(0.05, 0.09, 0.02), vec3(0.15, 0.23, 0.05), n), moss * 0.85);
	ALBEDO = c;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = mix(1.3, 0.35, young);
	ROUGHNESS = r.g;
	SPECULAR = 0.35;
	AO = mix(1.0, r.r, 0.8) * mix(0.5, 1.0, smoothstep(0.0, 0.18, wpos.y));
	AO_LIGHT_AFFECT = 0.35;
}
