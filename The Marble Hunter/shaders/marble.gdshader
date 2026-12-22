shader_type spatial;
// A glass marble: the line of sight bends into the glass and lands on a painted core inside it. The picture is wrapped over the
// front half and mirrored onto the back half, so there is no seam.
uniform sampler2D art : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec3 rim : source_color = vec3(1.0);
uniform float glow = 0.45;
instance uniform float fade = 1.0;
varying vec3 op;
varying vec3 ov;
void vertex() { op = VERTEX; ov = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
vec2 wrap(vec3 d) { float r = acos(clamp(abs(d.z), 0.0, 1.0)) / 1.5708; return 0.5 + d.xy / max(length(d.xy), 1e-4) * r * 0.485; }
void fragment() {
	vec3 n = normalize(op), v = normalize(ov);
	vec3 r = refract(v, n, 1.0 / 1.42);
	float b = dot(n, r), c = 1.0 - 0.80 * 0.80, h = b * b - c;
	vec3 far = n - 2.0 * b * r;
	vec3 hit = h > 0.0 ? normalize(n + r * (-b - sqrt(h))) : normalize(far);
	vec3 a = texture(art, wrap(hit)).rgb;
	float face = clamp(dot(-v, n), 0.0, 1.0);
	float fres = pow(1.0 - face, 3.0);
	float shell = h > 0.0 ? 1.0 : 0.55;
	// a few air bubbles close to the surface
	vec3 q = n * 5.0; vec3 id = floor(q); float bub = fract(sin(dot(id, vec3(12.9, 78.2, 37.7))) * 43758.5);
	float bb = step(0.93, bub) * smoothstep(0.26, 0.2, length(fract(q) - 0.5)) * smoothstep(0.1, 0.2, length(fract(q) - 0.42));
	vec3 col = a * shell * (0.55 + 0.45 * face) + rim * bb * 0.35;
	ALBEDO = col * 0.75;
	EMISSION = (col * col * glow * 1.7 + col * glow * 0.45 + rim * fres * (0.25 + glow * 0.55)) * fade;
	ROUGHNESS = 0.05; SPECULAR = 0.9; CLEARCOAT = 1.0; CLEARCOAT_ROUGHNESS = 0.03;
}
