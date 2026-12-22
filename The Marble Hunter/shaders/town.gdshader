shader_type spatial;
// Everything the houses and props are built from. The vertex color tints it, "tint" is the paint color of one house.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec2 scale = vec2(1.0);
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float bump = 1.0;
uniform float tinted = 0.0;
uniform float glow = 0.0;
instance uniform vec3 tint : source_color, instance_index(0) = vec3(1.0);
instance uniform float power : instance_index(1) = 1.0;
varying float height;
uniform float see = 0.0;      // how far the marble is from the camera: leaves and trunks in between turn see-through
bool hides_marble(vec3 v, vec2 px) {
	float z = -v.z;
	float r = length(v.xy) / max(z, 0.1);
	float gone = max(1.0 - smoothstep(1.5, 3.5, z), (1.0 - smoothstep(see - 1.8, see - 0.6, z)) * (1.0 - smoothstep(0.30, 0.55, r)));
	return gone > fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715)))) * 0.98 + 0.01;
}
void vertex() { height = VERTEX.y; }
void fragment() {
	if (see > 0.0 && !IN_SHADOW_PASS && hides_marble(VERTEX, FRAGCOORD.xy)) { discard; }
	vec4 t = texture(tex, UV * scale);
	vec3 c = t.rgb * COLOR.rgb * mix(vec3(1.0), tint * 1.25, tinted);
	c *= mix(0.72, 1.0, smoothstep(-0.2, 1.3, height));
	ALBEDO = c;
	NORMAL_MAP = texture(nrm, UV * scale).rgb;
	NORMAL_MAP_DEPTH = bump;
	ROUGHNESS = clamp(rough + (0.5 - dot(t.rgb, vec3(0.33))) * 0.25, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = 0.4;
	EMISSION = c * glow * power;
}
