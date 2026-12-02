shader_type spatial;
// The isometric test's toon look: the vertex colour (the camp's paint, softened, times a height-based contact shade) lit in three
// flat bands with small steps, so the shapes read without a harsh shadow side. The ground (use_earth) samples the painted packed-earth
// texture in world space, tinted by its vertex colour so the cell patches and the path still show. Compatibility renderer: one
// light, no specular. The ink round the shapes is camp_3d_outline.gdshader, the next pass.
// Double-sided: the kit's loose sheets (canvas quads, tiles) are not all wound one way, and Godot flips the normal on the back.
render_mode specular_disabled, cull_disabled;

uniform bool use_earth = false;
uniform sampler2D earth : source_color, filter_linear_mipmap, repeat_enable;
uniform float earth_tile_m = 8.0;
// The colour the earth texture was painted against: the vertex colour divided by this tints the texture toward the cell patches.
uniform vec3 tint_ref = vec3(0.48, 0.36, 0.22);
uniform float tint_strength = 0.6;
// Dims the painted earth so the ground sits behind the buildings, not in front of them.
uniform float earth_gain = 0.72;
// The shadow band is cooler and only a little darker than the sunlit one, so the jump between bands is small.
uniform vec3 shadow_tint : source_color = vec3(0.82, 0.78, 0.76);
uniform float sun_strength = 1.18;

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (use_earth) {
		base = earth_gain * texture(earth, world_xz / earth_tile_m).rgb * mix(vec3(1.0), COLOR.rgb / tint_ref, tint_strength);
	}
	ALBEDO = base;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	// Lit, half-lit and shadow bands, with the steps between them kept small.
	float lit = ndl > 0.6 ? 1.0 : (ndl > 0.2 ? 0.6 : 0.0);
	vec3 sun = mix(shadow_tint, vec3(1.0), lit);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * sun * sun_strength * ATTENUATION;
}
