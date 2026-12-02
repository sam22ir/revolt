shader_type spatial;
// The ink round the camp's 3D shapes: the back faces pushed out along their normals and drawn in a dark warm brown, so a line shows
// where a shape ends against what is behind it. `width` is in metres and the scene sets it from the camera, so the line stays the same
// number of screen pixels at every zoom. Divided by the node's scale, so a scaled figure gets the same line as a building.
render_mode unshaded, cull_front;

uniform float width = 0.06;
uniform vec4 ink : source_color = vec4(0.35, 0.24, 0.17, 1.0);  // #5a3d2b, a warm brown rather than black

void vertex() {
	float s = max(length(MODEL_MATRIX[0].xyz), 0.0001);
	VERTEX += NORMAL * (width / s);
}

void fragment() {
	ALBEDO = ink.rgb;
}
