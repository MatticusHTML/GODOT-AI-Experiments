shader_type spatial;
render_mode cull_disabled, world_vertex_coords, depth_draw_opaque;
#include "wind.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 crown_center = vec3(0.05, 2.3, 0.0);
uniform vec3 sun_tint : source_color = vec3(0.86, 0.95, 0.30);
uniform float leaf_scale = 1.0;

varying vec3 bent;
varying vec3 tx;
varying vec3 ty;
varying vec4 info; // random, random, how far out in the crown, random

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 axis = normalize(MODEL_MATRIX[1].xyz);
	vec3 side = normalize(MODEL_MATRIX[0].xyz);
	vec3 v = (VERTEX - origin) * leaf_scale;
	info = INSTANCE_CUSTOM;
	float t = wind_time;
	float flut = (sin(t * (3.2 + info.x * 2.6) + info.x * 40.0) * 0.20 + sin(t * 7.3 + info.y * 50.0) * 0.07) * wind_gust + sin(t * 42.0 + info.x * 30.0) * 0.35 * tree_shake;
	float nod = sin(t * (2.1 + info.y) + info.y * 60.0) * 0.12 * wind_gust;
	// twist round the stalk, then nod up and down
	v = v * cos(flut) + cross(axis, v) * sin(flut) + axis * dot(axis, v) * (1.0 - cos(flut));
	v = v * cos(nod) + cross(side, v) * sin(nod) + side * dot(side, v) * (1.0 - cos(nod));
	VERTEX = origin + v + tree_sway(origin, NODE_POSITION_WORLD);
	bent = normalize(origin - (NODE_POSITION_WORLD + crown_center) + vec3(0.0, 0.35, 0.0));
	tx = side;
	ty = axis;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_tex, 0));
	vec3 nm = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	vec3 geo = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	geo = normalize(geo + (tx * nm.x + ty * nm.y) * 0.9);
	vec3 n = normalize(mix(geo, bent, 0.32));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 col = c.rgb;
	col = mix(col, col * vec3(1.35, 1.18, 0.62), smoothstep(0.55, 1.0, info.x) * 0.8);
	col = mix(col, col * vec3(0.68, 0.90, 0.85), smoothstep(0.55, 1.0, info.y) * 0.7);
	if (!FRONT_FACING) col = mix(col, vec3(dot(col, vec3(0.33))) * vec3(0.95, 1.15, 0.75) * 1.25, 0.45);
	float deep = mix(0.26, 1.0, info.z);
	ALBEDO = col * deep * 1.32;
	BACKLIGHT = c.rgb * sun_tint * 1.5 * deep;
	ROUGHNESS = FRONT_FACING ? 0.40 : 0.8;
	SPECULAR = 0.45;
	AO = deep;
	AO_LIGHT_AFFECT = 0.25;
}
