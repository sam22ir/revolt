shader_type spatial;
// A soft dark disc under each soldier, in place of the soldier's own shadow (the soldiers do not cast shadows; a blob costs one
// instanced quad for the whole group). Unshaded, no depth write, so it only darkens the ground it lies on.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 shade : source_color = vec4(0.22, 0.14, 0.09, 1.0);
uniform float strength = 0.32;

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = shade.rgb;
	ALPHA = smoothstep(1.0, 0.25, d) * strength;
}
