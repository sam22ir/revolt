shader_type spatial;
// The isometric test's toon look: the palette colour times the baked vertex colour (light and contact shade), lit in three flat
// bands. Compatibility renderer: no specular, one light. The ink round the shapes is the next pass (camp_3d_outline.gdshader).
// Double-sided: the kit's loose sheets (canvas quads, tiles) are not all wound one way, and Godot flips the normal on the back.
render_mode specular_disabled, cull_disabled;

uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
// Shadow side of a band is cooler and darker, the way a painted camp reads in sunlight.
uniform vec3 shadow_tint : source_color = vec3(0.62, 0.6, 0.66);
uniform float sun_strength = 0.8;

void fragment() {
	ALBEDO = texture(palette, UV).rgb * COLOR.rgb;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float band = ndl > 0.6 ? 1.0 : (ndl > 0.2 ? 0.8 : 0.0);
	// The sun's share: lit band full, the middle band softer, the shadow band replaced by the tint.
	vec3 sun = mix(shadow_tint, vec3(1.0), band);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * sun * sun_strength * ATTENUATION;
}
