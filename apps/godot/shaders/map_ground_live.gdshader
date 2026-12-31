shader_type canvas_item;
// A painted tile of the world map's land (map_ground_bake.gdshader) with what moves on it: the sea, the ripples of rivers and pools, dust, mist
// and the shadows of clouds. Most pixels are one look at the tile and one at the clouds.
#include "res://shaders/map_ground.gdshaderinc"

void fragment() {
	vec4 tile = texture(TEXTURE, UV);
	vec3 colour = tile.rgb;
	vec2 t = tile_of(world);
	if (tile.a < 0.98) {
		float px = max(fwidth(world.x), 0.0001);
		float near_view = 1.0 - smoothstep(1.4, 3.4, px);
		if (tile.a > 0.45) {
			float river = step(1.0 - tile.a, POOL_MARK + 0.01);
			colour = mix(colour, rippled(colour, world, mix(1.6, 0.5, river), 0.0, near_view), river > 0.5 ? (1.0 - tile.a) / POOL_MARK : (1.0 - tile.a) / RIVER_MARK);
		} else {
			vec4 n_wide = texture(noise_tex, world / vec2(2300.0, 1150.0));
			vec4 n_mid = texture(noise_tex, world / vec2(610.0, 305.0) + 0.37);
			vec4 n_fine = texture(noise_tex, world / vec2(150.0, 75.0) + 0.71);
			float north = max(max(max(-t.x, -t.y), t.x - map_size), 0.0);
			Shore sh = shore_at(t, north, lagoon_at(t, n_fine), n_wide, n_mid, n_fine);
			float lap = lap_at(n_mid);
			float light = drift_of(n_wide);
			// The tile's colour has the drift of light already.
			colour = sea_over(colour / light, world, t, sh, lap, wet_at(sh, lap), px, near_view, n_wide, n_mid, n_fine);
			colour = (north > 6.0 ? far_sea(colour, north) : colour) * light;
		}
	}
	float south_by = max(max(-t.x, -t.y), t.x - map_size) > 0.0 ? -99.0 : t.y - map_size;
	if (south_by > -1.0) {
		colour = dust_over(colour, world, south_by, texture(noise_tex, world / vec2(2300.0, 1150.0)));
	}
	if (mist > 0.01 && south_by < 2.0 && far < 1.0) {
		vec4 land_here = texture(land, place(t));
		colour = mist_over(colour, world, land_here.r, texture(feature, along(t)).g, (land_here.g < 1.5 ? 1.0 : 0.25) * (1.0 - smoothstep(-6.0, 2.0, south_by)));
	}
	colour *= cloud_at(world);
	COLOR = vec4(colour * tint.rgb, tint.a);
}
