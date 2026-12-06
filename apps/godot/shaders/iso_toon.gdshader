shader_type spatial;
// The isometric test's toon look: the vertex colour (the camp's paint, softened, times a height-based contact shade) lit in three
// flat bands with small steps, so the shapes read without a harsh shadow side. The ground (use_earth) samples the painted packed-earth
// texture in world space (three planes, by slope), tinted by its vertex colour so the cell patches and the path still show. Compatibility renderer: one
// light, no specular. The ink round the shapes is camp_3d_outline.gdshader, the next pass.
// Double-sided: the kit's loose sheets (canvas quads, tiles) are not all wound one way, and Godot flips the normal on the back.
render_mode specular_disabled, cull_disabled;

uniform bool use_earth = false;
// The painted materials: one 4 x 2 atlas shared by every model. UV is the box projection in tiles (two metres a tile), UV2 the
// top-left corner of the face's cell. The tile repeats inside its cell; the derivatives come from the unwrapped UV, so the mip
// levels do not seam at the repeat.
uniform bool use_atlas = false;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 cell_size = vec2(0.25, 0.5);
// How much each kit's vertex colour (the camp's paint, with the contact shade) tints the painted swatch.
uniform float paint_tint = 0.45;
// The swatch's contrast: 1.0 keeps the painted strokes as they are, lower mixes them toward the cell's average tone (sampled from a
// coarse mip), so the walls and roofs read as soft paint at phone size rather than busy detail.
uniform float paint_contrast = 0.6;
// Pulls the painted swatches toward their grey and darkens them a little: the roofs and walls were too orange and bright in the sun.
uniform float paint_desat = 0.35;
uniform float paint_gain = 0.9;
uniform sampler2D earth : source_color, filter_linear_mipmap, repeat_enable;
uniform float earth_tile_m = 8.0;
// The colour the earth texture was painted against: the vertex colour divided by this tints the texture toward the cell patches.
uniform vec3 tint_ref = vec3(0.48, 0.36, 0.22);
uniform float tint_strength = 0.6;
// Dims the painted earth so the ground sits behind the buildings, not in front of them.
uniform float earth_gain = 0.52;
// Pulls the earth toward its own grey: the painted ground was too orange against the dusty roofs.
uniform float earth_desat = 0.3;
// The earth tile's mean brightness (its mean colour 213, 171, 112 in the shader's units), the reference for the large patches.
uniform float earth_mean_lum = 0.69;
uniform float macro_amount = 1.0;
// A cliff face: how much darker it is than the ground, and the layered bands up the wall (their strength, and bands per metre in radians).
uniform float cliff_dark = 0.05;
uniform float strata_amount = 0.07;
uniform float strata_freq = 2.4;
// How much of the sun the shadow band keeps, for a face turned from the sun and for a cast shadow alike. With the ambient light on top
// the lit side stays under white (sun_strength 1.18 and 0.5 ambient clipped anything but dark paint to white) and the shadows read
// as shadows, not as a smudge of ambient light alone.
uniform vec3 shadow_tint : source_color = vec3(0.25, 0.24, 0.245);
uniform float sun_strength = 0.9;
// 1.0 keeps the paint's colours, lower drains them toward grey.
uniform float saturation = 0.8;
// Where the sun's shadow edge starts and ends (the shadow map's own value runs 0 in shadow to 1 in sun across a soft edge).
uniform vec2 cast_edge = vec2(0.3, 0.7);

varying vec3 world_pos;
varying vec3 world_n;
// 1.0 on the awning cloth's atlas cell (the top-right cell, canvas), else 0.0: read in light().
varying float canvas_mark;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	canvas_mark = (UV2.x > 0.7 && UV2.y < 0.25) ? 1.0 : 0.0;
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (use_earth) {
		// Three planes, blended by the surface's slope: seen from above the earth is one plane, but on a cliff face that plane is
		// stretched down the wall into streaks, so a steep face takes the texture from the plane it faces.
		vec3 w = pow(abs(world_n), vec3(4.0));
		w /= w.x + w.y + w.z;
		vec3 earth_rgb = w.y * texture(earth, world_pos.xz / earth_tile_m).rgb
			+ w.x * texture(earth, world_pos.zy / earth_tile_m).rgb
			+ w.z * texture(earth, world_pos.xy / earth_tile_m).rgb;
		earth_rgb = mix(vec3(dot(earth_rgb, vec3(0.299, 0.587, 0.114))), earth_rgb, 1.0 - earth_desat);
		// The tint only shifts the earth toward the cell's colour: a pale vertex colour (the back wall behind the command post) must not
		// multiply it to white, so the ratio is held within a range.
		vec3 tint = clamp(COLOR.rgb / tint_ref, vec3(0.55), vec3(1.5));
		base = earth_gain * earth_rgb * mix(vec3(1.0), tint, tint_strength);
		// Large patches of lighter and darker ground (the same texture at 1/6 the size, blurred to its coarsest mip), so the one tile
		// does not read as a repeat and the ground is not one flat tone.
		float macro = dot(textureLod(earth, world_pos.xz / (earth_tile_m * 6.3), 5.0).rgb, vec3(0.299, 0.587, 0.114)) / earth_mean_lum;
		base *= clamp(1.0 + (macro - 1.0) * macro_amount, 0.88, 1.12);
		// A cliff face (steep) is darker and layered: bands of rock up the wall, broken by the same patches, so the wall, the boulders
		// and the ground are three different surfaces and not one tone.
		float steep = 1.0 - w.y;
		float strata = 0.5 + 0.5 * sin(world_pos.y * strata_freq + 0.9 * sin(dot(world_pos.xz, vec2(0.21, 0.17))));
		base *= mix(1.0, (1.0 - cliff_dark) * (1.0 - strata_amount + 2.0 * strata_amount * strata), steep);
	} else if (use_atlas) {
		// The repeat is taken inside the cell with a 1/64 inset, so mip bleed from the neighbouring cell cannot show at the edge.
		vec2 inset = cell_size * (1.0 / 64.0);
		vec2 at = UV2 + inset + fract(UV) * (cell_size - 2.0 * inset);
		vec3 paint = textureGrad(atlas, at, dFdx(UV) * cell_size, dFdy(UV) * cell_size).rgb;
		// The cell's average tone, from a coarse mip (the cell is a few texels there): the contrast is pulled toward it.
		vec3 mean_tone = textureLod(atlas, UV2 + cell_size * 0.5, 6.0).rgb;
		paint = mix(mean_tone, paint, paint_contrast);
		paint = mix(vec3(dot(paint, vec3(0.299, 0.587, 0.114))), paint, 1.0 - paint_desat) * paint_gain;
		base = paint * mix(vec3(1.0), COLOR.rgb * 1.3, paint_tint);
	}
	// The grade: the whole camp pulled toward the painted camp's saturation (the painting's mean saturation is 0.48, the 3D's was 0.61).
	ALBEDO = mix(vec3(dot(base, vec3(0.299, 0.587, 0.114))), base, saturation);
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	// Lit, half-lit and shadow bands, with the steps between them kept small.
	float lit = ndl > 0.6 ? 1.0 : (ndl > 0.2 ? 0.6 : 0.0);
	// A cast shadow joins the shadow band instead of switching the sun off: the ambient light alone made it far darker than a face
	// turned from the sun. Its soft edge is tightened so it reads as a toon shadow, not a smudge.
	float cast = smoothstep(cast_edge.x, cast_edge.y, ATTENUATION);
	// The awning cloth is a thin double-sided sheet: it shadowed itself in a grid of blocks (the shadow map's texels), so it takes the
	// sun's shadow from nothing.
	cast = mix(cast, 1.0, canvas_mark);
	vec3 sun = mix(shadow_tint, vec3(1.0), lit * cast);
	// Sunlit albedo is pulled down a little before the light, so bright whitewash keeps its texture instead of clipping to white.
	vec3 lit_albedo = ALBEDO * (1.0 - 0.18 * lit * max(max(ALBEDO.r, ALBEDO.g), ALBEDO.b));
	DIFFUSE_LIGHT += lit_albedo * LIGHT_COLOR * sun * sun_strength;
}
