shader_type spatial;
render_mode cull_front, unshaded;
// INVERTED-HULL OUTLINE. Draws the mesh a second time, pushed out along its normals, showing only the back faces.
// What is left peeking out around the silhouette is the outline. Use as the Next Pass of a toon material.

uniform float thickness = 0.03;
uniform vec4 color : source_color = vec4(0.05, 0.02, 0.1, 1.0);

void vertex() {
	VERTEX += NORMAL * thickness;
}

void fragment() {
	ALBEDO = color.rgb;
}
