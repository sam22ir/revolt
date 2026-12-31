void fragment() {
	float px = max(fwidth(world.x), 0.0001);
	// Thin lines fade when the map is far away instead of shimmering.
	float near_view = 1.0 - smoothstep(1.4, 3.4, px);
	vec4 n_wide = texture(noise_tex, world / vec2(2300.0, 1150.0));
	vec4 n_mid = texture(noise_tex, world / vec2(610.0, 305.0) + 0.37);
	vec4 n_fine = texture(noise_tex, world / vec2(150.0, 75.0) + 0.71);
	vec2 t = tile_of(world);
	float outside = past_edge(t);
	// Which border is near: the sea past the upper edges and the right one, the desert past the last row.
	float north = max(max(max(-t.x, -t.y), t.x - map_size), 0.0);
	float south = outside * step(north, 0.001);
	// The desert comes a little way in: how far past the lower edges, below zero inside.
	float south_by = north > 0.0 ? -99.0 : t.y - map_size;
	float country = country_at(t, n_mid, n_fine);
	float slice = country * KINDS;
	float lagoon = lagoon_at(t, n_fine);
#ifdef BAKE
	float mark = 1.0;
#endif

	// The shape of the land moves with the noise, the materials' edges move more. The mountains' noise is read at the foot of the
	// rock, so a cliff does not shear along its height.
	vec2 shake = (n_mid.rg - 0.5) * 0.34 + (n_fine.rg - 0.5) * 0.10;
	vec2 tm = t + (n_mid.rg - 0.5) * 1.1 + (n_fine.rg - 0.5) * 0.18;

	// ---- The mountains: from the highest terrace down, the first land that reaches up to this pixel is what shows here.
	float lvl = 0.0;
	float depth = -1.0;
	float foot = 0.0;
	vec2 edge_at = t;
	float ahead = max(max(texture(land, place(t)).g, texture(land, place(t + 0.9)).g), max(texture(land, place(t + 1.8)).g, texture(land, place(t + 2.7)).g));
	if (ahead > 1.25 && outside < 3.5) {
		float before = 0.0;
		float z = LIFT_4 + 2.0;
		for (int i = 0; i < 22; i++) {
			vec2 q = t + vec2((z - HILL) / 48.0) + shake;
			float r = rise_at(q);
			float l = level_of(r);
			float up = lift_of(l);
			if (l > 1.5 && up >= z) {
				lvl = l;
				if (i > 0 && level_of(before) < l) {
					// We came in through the front of this terrace: rock. Its foot is where the edge crosses.
					float th = l - 0.5;
					float at = clamp((th - before) / max(r - before, 0.001), 0.0, 1.0);
					float z_edge = z + STEP * (1.0 - at);
					if (z_edge < up - 0.5) {
						depth = up - z_edge;
						foot = z_edge;
						edge_at = q;
					}
				}
				break;
			}
			before = r;
			z -= STEP;
			if (z < HILL) {
				break;
			}
		}
	}
	bool on_top = lvl > 1.5 && depth < 0.0;
	// The spot of ground this pixel shows.
	vec2 g = on_top ? t + vec2((lift_of(lvl) - HILL) / 48.0) : t;
	vec2 gm = on_top ? tm + (g - t) : tm;
	vec4 here = texture(land, place(g + shake));
	vec4 soil = texture(land, place(gm));
	vec4 feat = texture(feature, along(t + (n_fine.ba - 0.5) * 0.16));
	float relief = clamp(1.0 - outside * 0.5, 0.0, 1.0);

	float hill = step(hills_from, here.r) * step(outside, 0.6);

	vec2 uv = world / REPEAT;
	vec3 sand = texture(grounds, vec3(uv, slice + SAND)).rgb;
	vec3 colour;
	// How much of this pixel is water: freed land's green leaves it alone.
	float watery = 0.0;
	if (depth >= 0.0) {
		// ---- A rock face. Its layers run level through the whole country.
		float v = clamp((LIFT_4 + 8.0 - foot) / CLIFF.y, 0.02, 0.98);
		float turn = rise_at(edge_at + tile_of(vec2(10.0, 0.0))) - rise_at(edge_at - tile_of(vec2(10.0, 0.0)));
		vec3 rock = texture(cliff_tex, vec3((world.x + turn * 14.0) / CLIFF.x, v, country)).rgb;
		float whole = lift_of(lvl) - HILL;
		float deep = clamp(depth / 46.0, 0.0, 1.0);
		// The sun stands front left: faces turned right are in shade.
		float shade = smoothstep(-0.5, 0.5, -turn + (n_fine.r - 0.5) * 0.5);
		colour = rock * mix(vec3(1.20, 1.14, 1.06), vec3(0.82, 0.73, 0.73), shade);
		colour *= mix(1.04, 0.90, deep);
		// A pale cap and grass hanging over the edge.
		float hang = 3.5 + 5.0 * n_fine.b;
		colour = mix(colour, CAP * mix(1.06, 0.76, shade), (1.0 - smoothstep(hang, hang + 1.0, depth)) * 0.75);
		float bottom = foot - lift_of(level_of(rise_at(edge_at + vec2(0.35))));
		colour *= 1.0 - 0.32 * (1.0 - smoothstep(0.0, 10.0, bottom));
		colour = ink_over(colour, (1.0 - smoothstep(0.7, 1.5 + px, depth)) * mix(0.35, 0.95, near_view));
		colour = ink_over(colour, (1.0 - smoothstep(0.6, 1.8 + px, bottom)) * mix(0.2, 0.75, near_view));
	} else {
		// ---- The grounds.
		float ragged = (n_fine.r - 0.5) * 0.16 + (n_mid.b - 0.5) * 0.22;
		float green = soil.b + ragged;
		float grove = (0.5 - soil.a) * 2.0;
		float rocks = (soil.a - 0.5) * 2.0;
		float road = feat.r * NEAR + outside * 0.12;
		float bed = feat.g * NEAR + south * 0.30;
		float pool = feat.b * FAR;
		green -= country < 0.5 ? 0.10 : 0.0;
		if (on_top) {
			// Terraces are out of reach of what runs on the ground below; high meadows, then bare stone.
			road = 9.0;
			bed = 9.0;
			pool = 9.0;
			green = 0.62 + ragged * 1.5 + (soil.b - 0.5) * 0.5 - (lvl - 2.0) * 0.10;
			rocks = (lvl - 2.0) * 0.22 + ragged;
			grove = 0.0;
		}
		// Water greens the land beside it.
		float oasis = 1.0 - smoothstep(0.9, 1.75, pool + ragged);
		float wet_side = 1.0 - smoothstep(0.42, 0.80, bed + ragged * 0.8);
		green = max(green, max(oasis * 1.2, wet_side * 0.98));
		green += max(grove, 0.0) * 0.25;
		float leaving = smoothstep(-3.0, 2.0, south_by + ragged * 6.0 + (n_wide.r - 0.5) * 4.0);
		green -= leaving * 1.4;
		rocks -= leaving;
		float soft = 0.010 + px * 0.004;
		colour = sand;

		// Dunes on bare, level ground, and all over the desert.
		float desert = smoothstep(-2.0, 3.0, south_by + ragged * 6.0 + (n_wide.r - 0.5) * 4.0);
		float bare = (1.0 - smoothstep(0.26, 0.38, soil.b)) * smoothstep(0.50, 0.60, n_wide.r) * (1.0 - smoothstep(0.05, 0.2, rocks)) * (1.0 - hill);
		bare *= smoothstep(0.30, 0.55, road) * smoothstep(0.5, 0.75, bed) * (on_top ? 0.0 : 1.0);
		bare = max(bare, desert);
		if (bare > 0.01) {
			colour = mix(colour, colour * vec3(1.04, 0.95, 0.82), desert);
			vec2 d = desert < 0.99 ? dunes(world, 64.0, 2.2, 2.4, n_wide, n_mid, n_fine, 0.0, px) : vec2(1.0, 0.0);
			if (desert > 0.0) {
				d = mix(d, dunes(world, 126.0, 1.1, 1.3, n_wide, n_mid, n_fine, 0.25, px), smoothstep(0.2, 0.6, desert));
			}
			colour *= mix(1.0, d.x, bare);
			colour = ink_over(colour, d.y * bare * 0.5 * near_view);
		}

		float steppe = smoothstep(0.46 - soft, 0.46 + soft, green);
		float meadow = smoothstep(0.62 - soft, 0.62 + soft, green);
		float stony = smoothstep(0.30 - soft, 0.30 + soft, rocks + ragged * 1.4 - max(green - 0.6, 0.0));
		float wood = (1.0 - smoothstep(0.315 - soft * 0.5, 0.315 + soft * 0.5, soil.r + ragged * 0.12 + leaving * 0.4)) * (on_top ? 0.0 : 1.0);
		if (steppe > 0.0) {
			colour = mix(colour, texture(grounds, vec3(uv, slice + STEPPE)).rgb, steppe);
		}
		if (meadow > 0.0) {
			colour = mix(colour, texture(grounds, vec3(uv, slice + MEADOW)).rgb * mix(vec3(1.0), vec3(0.93, 0.98, 0.95), smoothstep(0.75, 0.95, green)), meadow);
		}
		if (stony > 0.0) {
			colour = mix(colour, texture(grounds, vec3(uv, slice + GRAVEL)).rgb, stony);
		}
		if (wood > 0.0) {
			colour = mix(colour, texture(grounds, vec3(uv, slice + FOREST)).rgb, wood);
		}
		// Each land's own light: Tamoura gold and dry, Lanrei deep jade, Cimarela lime over red earth.
		if (country > 1.5) {
			vec3 earth = mix(colour * vec3(1.16, 0.80, 0.58), colour * vec3(1.03, 1.05, 0.76), max(steppe, max(meadow, wood)));
			colour = mix(earth, colour, max(stony, desert) * 0.7);
		} else if (country > 0.5) {
			colour *= mix(vec3(0.86, 0.90, 0.78), vec3(0.64, 0.93, 0.80), max(steppe, max(meadow, wood)) * (1.0 - stony * 0.6));
		} else {
			colour *= mix(vec3(1.05, 1.00, 0.92), vec3(1.10, 0.99, 0.78), max(steppe, max(meadow, wood)));
		}
		// A shade just outside the greener patches, so they sit on the sand like turf.
		float fringe = (smoothstep(0.592, 0.618, green) - meadow) * 0.14 + (smoothstep(0.435, 0.458, green) - steppe) * 0.07;
		fringe += max((1.0 - smoothstep(0.317, 0.335, soil.r + ragged * 0.12 + leaving * 0.4)) - wood, 0.0) * 0.16;
		colour *= 1.0 - max(fringe, 0.0);
		// A hill is the same ground swelling up: its side towards the sun is lit and the other falls into shade.
		if (!on_top && lvl < 1.5 && here.r > hills_from - 0.20 && here.r < hills_from + 0.20 && outside < 2.0) {
			vec2 sun = tile_of(vec2(-24.0, 15.0));
			vec2 h0 = t + shake * 1.4;
			float swell = (mound(h0 - sun) - mound(h0 + sun)) * relief;
			colour *= 1.0 + max(swell, 0.0) * vec3(0.30, 0.27, 0.18);
			colour *= 1.0 - max(-swell, 0.0) * vec3(0.44, 0.46, 0.38);
		}
		if (on_top) {
			colour = mix(colour, colour * vec3(1.08, 1.05, 1.0) + 0.02, (lvl - 1.0) * 0.33);
		} else if (lvl < 1.5) {
			// Scree under the cliffs, and the mountain's shade on the land to its right.
			float scree = smoothstep(1.10, 1.32, here.g + ragged * 0.3) * relief;
			colour = mix(colour, texture(grounds, vec3(uv, slice + GRAVEL)).rgb * 0.98, scree * 0.85);
		}
		if (!on_top || lvl < 3.5) {
			float own = on_top ? lvl : 1.0;
			float cast = max(level_of(rise_at(g + shake - tile_of(vec2(13.0, -9.0)))), level_of(rise_at(g + shake - tile_of(vec2(26.0, -16.0))))) - own;
			colour *= mix(vec3(1.0), vec3(0.72, 0.68, 0.74), clamp(cast, 0.0, 1.0) * relief);
		}

		// ---- Rivers.
		float bank = 0.36 + (n_mid.g - 0.5) * 0.16 + (n_fine.r - 0.5) * 0.05;
		if (bed < bank + 0.20) {
			float inside = 1.0 - smoothstep(bank - 0.01, bank + 0.01, bed);
			float deep = smoothstep(bank - 0.05, bank - 0.24, bed);
			vec3 water = water_at(world, deep, WATER * 1.06, DEEP * 1.05, 1.6, 0.0, near_view);
			// The far bank hangs over the water: a strip of cut earth, its foot wet.
			vec2 ft = t + (n_fine.ba - 0.5) * 0.16;
			float above = texture(feature, along(ft - vec2(11.0 / 48.0))).g * NEAR;
			float above2 = texture(feature, along(ft - vec2(4.0 / 48.0))).g * NEAR;
			float wall = smoothstep(bank - 0.015, bank + 0.015, above);
			float wall_top = smoothstep(bank - 0.015, bank + 0.015, above2);
			vec3 earth = texture(cliff_tex, vec3(world.x / CLIFF.x * 1.3, 0.30 + 0.2 * n_fine.a, country)).rgb;
			water = mix(water, FOAM, (1.0 - smoothstep(0.0, 0.035, abs(bed - bank + 0.055 + 0.02 * sin(CLOCK * 1.4 + n_mid.b * 30.0)))) * 0.5 * (1.0 - wall));
			water = mix(water, water * 0.72, smoothstep(bank - 0.10, bank + 0.02, texture(feature, along(ft - vec2(17.0 / 48.0))).g * NEAR));
			water = mix(water, earth * mix(0.70, 0.98, wall_top), wall);
			colour = mix(colour, water, inside);
			watery = inside * (1.0 - wall);
			float line = 1.0 - smoothstep(0.010, 0.026 + px * 0.012, abs(bed - bank));
			colour = ink_over(colour, line * 0.8 * mix(0.5, 1.0, near_view));
			colour *= 1.0 - 0.10 * (1.0 - inside) * (1.0 - smoothstep(bank, bank + 0.12, bed));
#ifdef BAKE
			mark = 1.0 - RIVER_MARK * watery;
#endif
		}

		// ---- Roads, and the bridges that carry them over the rivers.
		float half_w = 0.21 + (n_fine.g - 0.5) * 0.06;
		float over = 1.0 - smoothstep(bank + 0.10, bank + 0.13, bed);
		if (over > 0.01 && road < 0.62) {
			vec2 grad = vec2(texture(feature, along(t + vec2(0.07, 0.0))).r - texture(feature, along(t - vec2(0.07, 0.0))).r,
					texture(feature, along(t + vec2(0.0, 0.07))).r - texture(feature, along(t - vec2(0.0, 0.07))).r);
			// The bridge's shade on the water, on the side away from the sun and below its deck.
			float shade_road = texture(feature, along(t - vec2(9.0 / 48.0))).r * NEAR;
			colour *= 1.0 - 0.34 * over * (1.0 - smoothstep(0.26, 0.31, shade_road));
			float smooth_road = feat.r * NEAR;
			float deck = 1.0 - smoothstep(0.262, 0.275, smooth_road);
			// Its stone side, seen below the near parapet.
			float side = (1.0 - smoothstep(0.262, 0.275, shade_road)) * (1.0 - deck);
			vec3 stone = texture(grounds, vec3(uv * 1.7, slice + GRAVEL)).rgb;
			colour = mix(colour, stone * vec3(0.62, 0.55, 0.52), side * over);
			vec2 way = normalize(vec2(-grad.y, grad.x) + 0.00001);
			float slab = fract(dot(t, way) * 5.0);
			vec3 paving = stone * vec3(1.08, 1.04, 0.98) * (0.96 + 0.06 * step(0.5, fract(dot(t, way) * 2.5)));
			paving = ink_over(paving, (1.0 - smoothstep(0.03, 0.09, slab)) * 0.35 * near_view);
			float parapet = smoothstep(0.195, 0.205, smooth_road);
			paving = mix(paving, stone * vec3(1.20, 1.14, 1.05), parapet);
			paving = ink_over(paving, (1.0 - smoothstep(0.006, 0.020, abs(smooth_road - 0.20))) * 0.55 * near_view);
			colour = mix(colour, paving, deck * over);
			colour = ink_over(colour, (1.0 - smoothstep(0.006, 0.022 + px * 0.01, abs(smooth_road - 0.268))) * 0.85 * over);
#ifdef BAKE
			// No water runs over a bridge.
			mark = mix(mark, 1.0, max(deck, side) * over);
#endif
		}
		if (road < half_w + 0.14 && over < 0.99) {
			float on = (1.0 - smoothstep(half_w - 0.012, half_w + 0.012, road)) * (1.0 - over);
			vec3 track = texture(grounds, vec3(uv * 1.3 + 0.17, slice + SAND)).rgb * vec3(1.08, 1.055, 1.02);
			float rut = 1.0 - smoothstep(0.02, 0.055, abs(road - 0.105));
			track *= 1.0 - rut * 0.17 * (0.6 + 0.4 * n_fine.r);
			colour = mix(colour, track, on);
			float rim = 1.0 - smoothstep(0.008, 0.024 + px * 0.012, abs(road - half_w));
			colour = ink_over(colour, rim * (1.0 - over) * 0.48 * smoothstep(0.30, 0.48, n_fine.a + 0.08) * mix(0.35, 1.0, near_view));
			colour *= 1.0 - 0.08 * (1.0 - on) * (1.0 - over) * (1.0 - smoothstep(half_w, half_w + 0.14, road));
		}

		// ---- Pools.
		float shore = 0.66 + (n_mid.r - 0.5) * 0.42;
		if (pool < shore + 0.3) {
			float wet = 1.0 - smoothstep(shore - 0.012, shore + 0.012, pool);
			vec3 water = water_at(world, smoothstep(shore - 0.10, shore - 0.40, pool), WATER * 1.12, DEEP, 0.5, 0.0, near_view);
			water = mix(water, FOAM, smoothstep(shore - 0.075, shore - 0.06, pool) * 0.6);
			colour *= mix(vec3(1.0), vec3(0.80, 0.80, 0.72), (1.0 - smoothstep(shore, shore + 0.26, pool)) * 0.8);
			colour = mix(colour, water, wet);
			watery = max(watery, wet);
#ifdef BAKE
			mark = mix(mark, 1.0 - POOL_MARK, wet);
#endif
			colour = ink_over(colour, (1.0 - smoothstep(0.016, 0.034 + px * 0.012, abs(pool - shore))) * 0.85);
		}

		// ---- The rim of raised land seen from behind and from the sides.
		if (on_top) {
			vec2 gs = g + shake;
			float r0 = rise_at(gs);
			float gx = rise_at(gs + tile_of(vec2(2.0, 0.0))) - r0;
			float gy = rise_at(gs + tile_of(vec2(0.0, 2.0))) - r0;
			float d = (r0 - (lvl - 0.5)) / max(length(vec2(gx, gy)) * 0.5, 0.0015);
			colour *= 1.0 + 0.10 * (1.0 - smoothstep(0.0, 10.0, d));
			colour = ink_over(colour, (1.0 - smoothstep(0.7, 1.6 + px, d)) * mix(0.4, 0.9, near_view));
		}
	}

	// ---- The sea along the edges and the lagoon it fills: a beach, breaking foam, then deep water.
	float at_sea_wet = 0.0;
	if ((north > 0.0 || lagoon > -2.0) && lvl < 1.5) {
		Shore sh = shore_at(t, north, lagoon, n_wide, n_mid, n_fine);
		float beach = smoothstep(0.25, 0.32, sh.coast) * (1.0 - sh.cape * (1.0 - step(1.10, sh.coast)));
		float lap = lap_at(n_mid);
		vec3 strand = mix(sand * vec3(1.10, 1.08, 1.04), sand * vec3(0.84, 0.80, 0.74), smoothstep(1.02, 1.16, sh.coast + lap - 1.22));
		colour = mix(colour, strand, beach);
		at_sea_wet = wet_at(sh, lap);
#ifdef BAKE
		// The live shader draws the water, unless this is the still chart.
		if (far <= 0.0 && sh.coast > 1.05) {
			mark = SEA_MARK;
		}
		if (far > 0.0)
#endif
		{
			colour = sea_over(colour, world, t, sh, lap, at_sea_wet, px, near_view, n_wide, n_mid, n_fine);
		}
		watery = max(watery, at_sea_wet);
	}

	// ---- Region borders: a soft shade and a dashed light line along the tile edges between regions, gold round liberated ones.
	if (outside <= 0.0) {
		vec2 cell = floor(t);
		vec2 f = t - cell;
		vec4 own = texture(regions, (cell + 0.5) / map_size);
		float d = 9.0;
		float gold = own.g;
		// Only near a tile's edge can a border be.
		float edge_near = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		for (int k = 0; k < 8 && edge_near < 0.17; k++) {
			vec2 o = vec2(float(k == 0) - float(k == 1) + float(k == 4) - float(k == 5) + float(k == 6) - float(k == 7), float(k == 2) - float(k == 3) + float(k == 4) - float(k == 5) - float(k == 6) + float(k == 7));
			vec2 nc = cell + o;
			if (nc.x < 0.0 || nc.y < 0.0 || nc.x >= map_size || nc.y >= map_size) {
				continue;
			}
			vec4 other = texture(regions, (nc + 0.5) / map_size);
			if (abs(other.r - own.r) > 0.001) {
				vec2 to = mix(f, 1.0 - f, step(0.5, o)) * abs(o);
				float dist = (abs(o.x) + abs(o.y)) > 1.5 ? length(to) : max(to.x, to.y);
				if (dist < d) {
					d = dist;
				}
				gold = max(gold, other.g);
			}
		}
		// Freed land greens again: what is grass is deeper, what is sand is warmer for it.
		colour = mix(colour, colour * vec3(0.90, 1.07, 0.74) + vec3(0.0, 0.015, 0.0), own.g * 0.5 * (1.0 - watery));
		float band = (1.0 - smoothstep(0.0, 0.16, d)) * (1.0 - at_sea_wet);
		colour *= 1.0 - band * 0.10;
		float dash = step(0.42, fract((t.x + t.y) * 2.2));
		float line = (1.0 - smoothstep(0.02, 0.045, d)) * dash * (1.0 - at_sea_wet);
		colour = mix(colour, mix(vec3(0.99, 0.94, 0.80), vec3(0.98, 0.78, 0.30), gold), line * mix(0.42, 0.85, gold) * mix(0.6, 1.0, near_view));
	}

#ifndef BAKE
	if (mist > 0.01 && south_by < 2.0 && far < 1.0) {
		colour = mist_over(colour, world, here.r, feat.g, (lvl < 1.5 ? 1.0 : 0.25) * (1.0 - smoothstep(-6.0, 2.0, south_by)));
	}
#endif

	// ---- Far out the sea darkens and the desert fades into dust.
	if (outside > 6.0) {
		colour = north > 0.0 ? far_sea(colour, north) : mix(colour, vec3(0.80, 0.66, 0.47), smoothstep(8.0, 40.0, outside) * 0.85);
	}

	// ---- Slow drifts of light and warmth, and cloud shadows passing.
	colour *= drift_of(n_wide);
#ifndef BAKE
	colour = dust_over(colour, world, south_by, n_wide);
	colour *= cloud_at(world);
#endif
	// ---- The whole country at once: a chart on old paper. Land in its own colours but quieter, each region washed in the colour of who
	// holds it, borders inked, and the sea in lines that follow the coast.
	if (far > 0.0) {
		vec3 chart = colour;
		float light = dot(colour, vec3(0.30, 0.59, 0.11));
		const vec3 PAPER = vec3(0.93, 0.84, 0.66);
		bool at_sea = at_sea_wet > 0.5;
		if (at_sea) {
			float c = max(north > 0.0 ? north - coast_out(t) + (n_wide.r - 0.5) * 1.1 : -99.0, lagoon + 1.0);
			chart = mix(vec3(0.55, 0.70, 0.66), vec3(0.36, 0.55, 0.56), smoothstep(1.0, 16.0, c));
			float every = 1.7;
			float line = abs(fract(c / every) - 0.5) * every;
			chart = mix(chart, vec3(0.22, 0.36, 0.38), smoothstep(every * 0.5 - px / 60.0, every * 0.5, line + px / 100.0) * (1.0 - smoothstep(3.0, 11.0, c)) * 0.55);
		} else {
			chart = mix(PAPER * (0.50 + 0.72 * light), colour * 1.04, 0.62);
			if (outside <= 0.0 && region_n > 0.5) {
				// The two nearest points decide the region and how far its border is.
				vec2 tw = t + (n_wide.rg - 0.5) * 5.0;
				vec2 at = floor(t / region_cell);
				float d1 = 1e9;
				float d2 = 1e9;
				vec2 s1 = vec2(0.0);
				vec2 s2 = vec2(0.0);
				for (int j = -1; j <= 1; j++) {
					for (int i = -1; i <= 1; i++) {
						vec2 cell = at + vec2(float(i), float(j));
						if (cell.x < 0.0 || cell.y < 0.0 || cell.x >= region_n || cell.y >= region_n) {
							continue;
						}
						vec2 site = texture(region_sites, (cell + 0.5) / region_n).rg;
						vec2 to = site - tw;
						float d = dot(to, to);
						if (d < d1) {
							d2 = d1;
							s2 = s1;
							d1 = d;
							s1 = site;
						} else if (d < d2) {
							d2 = d;
							s2 = site;
						}
					}
				}
				float border = (d2 - d1) / max(2.0 * distance(s1, s2), 0.001);
				float free = texture(regions, s1 / map_size).g;
				float free2 = texture(regions, s2 / map_size).g;
				vec3 wash = mix(vec3(0.80, 0.50, 0.38), vec3(0.42, 0.62, 0.33), free);
				float inner = 1.0 - smoothstep(0.0, 5.5, border);
				chart = mix(chart, wash * (0.55 + 0.62 * light), mix(0.20, 0.34, free) + 0.34 * inner);
				// What the army holds is hatched along its borders, as on an officer's chart.
				float hatch = smoothstep(0.30, 0.44, abs(fract((world.x + world.y * 2.0) / (px * 17.0)) - 0.5));
				chart = mix(chart, vec3(0.46, 0.16, 0.11), hatch * (1.0 - free) * (1.0 - smoothstep(0.6, 3.2, border)) * 0.55);
				float wide = px * mix(1.5, 2.2, max(free, free2)) / 48.0;
				vec3 ink = mix(vec3(0.34, 0.18, 0.12), vec3(0.93, 0.74, 0.27), step(0.5, max(free, free2)) * (1.0 - step(0.5, min(free, free2)) * 0.4));
				chart = mix(chart, ink, (1.0 - smoothstep(wide * 0.7, wide * 1.3, border)) * 0.92);
			}
		}
		// Old paper: darker and browner in blots.
		chart *= 0.93 + 0.14 * n_wide.a;
		colour = mix(colour, chart, far);
	}
#ifdef BAKE
	COLOR = vec4(colour, far > 0.0 ? 1.0 : mark);
#else
	// Times what the map is tinted by: evening and night fall over the land as over the trees.
	COLOR = vec4(colour * tint.rgb, 1.0);
#endif
}
