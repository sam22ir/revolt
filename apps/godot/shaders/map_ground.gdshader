shader_type canvas_item;
// The world map's land (docs/world-map.md): painted grounds that meet along ragged edges, mountains that climb in terraces of layered
// rock, running rivers with stone bridges, pools, roads, and the country's borders: the sea along the upper edges, the desert along the
// lower ones. Everything is read from two small fields over the map (GroundField) and shaken by noise, so no tile shows.
// Lengths are world px unless said otherwise.

// Per tile: r height (hills, woods), g the mountains' terraces (1 low land .. 4), b fertility, a rocks (above 0.5) or grove (below).
uniform sampler2D land : filter_linear, repeat_disable;
// Distances in tiles: r road, g river (both over NEAR), b pool (over FAR).
uniform sampler2D feature : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray grounds : filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_tex : filter_linear_mipmap, repeat_enable;
// Per tile: r the region (id / 255), g 1 where it is liberated.
uniform sampler2D regions : filter_nearest, repeat_disable;
uniform float map_size = 64.0;
uniform float hills_from = 0.58;

// Slices of `grounds` (tools/blender/world_land.py, COLOURS).
const float SAND = 0.0;
const float STEPPE = 1.0;
const float MEADOW = 2.0;
const float FOREST = 3.0;
const float GRAVEL = 4.0;
const float NEAR = 0.8;
const float FAR = 2.0;
const float REPEAT = 400.0;
const vec2 CLIFF = vec2(1024.0, 168.0);
// LandRelief.LIFT: how high each terrace stands. A hill's top stays on the grid (HILL px are taken off everything).
const float HILL = 20.0;
const float LIFT_2 = 62.0;
const float LIFT_3 = 104.0;
const float LIFT_4 = 148.0;
const float STEP = 7.0;
const vec3 INK = vec3(0.17, 0.115, 0.085);
const vec3 CAP = vec3(0.90, 0.78, 0.60);
const vec3 WATER = vec3(0.46, 0.67, 0.62);
const vec3 DEEP = vec3(0.27, 0.49, 0.50);
const vec3 SEA_DEEP = vec3(0.15, 0.35, 0.42);
const vec3 FOAM = vec3(0.93, 0.95, 0.88);

varying vec2 world;

void vertex() {
	world = VERTEX;
}

vec2 tile_of(vec2 w) {
	return vec2(w.y / 48.0 + w.x / 96.0, w.y / 48.0 - w.x / 96.0);
}

// The field's place for tile `t`: past the edge it is the map mirrored.
vec2 place(vec2 t) {
	return 1.0 - abs(mod(t / map_size, 2.0) - 1.0);
}

// The features' place: past the edge a river runs straight on (to the sea, or till the desert drinks it).
vec2 along(vec2 t) {
	return clamp(t / map_size, 0.0, 1.0);
}

// How far past the map's edge, in tiles.
float past_edge(vec2 t) {
	vec2 p = max(max(-t, t - map_size), 0.0);
	return max(p.x, p.y);
}

// The mountains' terraces at tile `t`, flattening out past the edge.
float rise_at(vec2 t) {
	return texture(land, place(t)).g - past_edge(t) * 0.9;
}

float level_of(float rise) {
	return 1.0 + step(1.5, rise) + step(2.5, rise) + step(3.5, rise);
}

float lift_of(float lvl) {
	return lvl < 1.5 ? HILL : (lvl < 2.5 ? LIFT_2 : (lvl < 3.5 ? LIFT_3 : LIFT_4));
}

vec3 ink_over(vec3 c, float amount) {
	return mix(c, c * 0.22 + INK * 0.75, clamp(amount, 0.0, 1.0));
}

// Running or lapping water: colour by depth, with drawn ripples that move. `calm` spreads them out (the open sea).
vec3 water_at(vec2 w, float deep, vec3 shallow, vec3 far_down, float speed, float calm, float near_view) {
	vec3 c = mix(shallow, far_down, deep);
	float a = texture(noise_tex, vec2(w.x / 210.0 + TIME * 0.010 * speed, w.y / 62.0 - TIME * 0.022 * speed)).r;
	float b = texture(noise_tex, vec2(w.x / 173.0 - w.y / 900.0 - TIME * 0.013 * speed, w.y / 54.0 - TIME * 0.015 * speed) + 0.43).g;
	// Where the wind ruffles the water: slow patches, so no pattern repeats over the open sea.
	vec4 wind = texture(noise_tex, vec2(w.x / 1370.0 + TIME * 0.002, w.y / 730.0) + 0.19);
	float ruffled = mix(1.0, smoothstep(0.50, 0.66, wind.b), calm);
	float ripple = abs(a - b);
	c *= 1.0 + 0.09 * (a + b - 1.0) + 0.16 * calm * (wind.a - 0.5);
	c = mix(c, FOAM, (1.0 - smoothstep(0.010, 0.030, ripple)) * smoothstep(0.52, 0.62, a) * 0.50 * near_view * ruffled * (1.0 - 0.35 * calm));
	c = mix(c, c * 0.76, (1.0 - smoothstep(0.010, 0.03, abs(ripple - 0.10))) * smoothstep(0.48, 0.60, b) * 0.35 * near_view * mix(1.0, 0.5 + 0.5 * ruffled, calm));
	return c;
}

// Dunes `wide` px apart: x their light and shade (1 is none), y how much of a crest's line is here.
vec2 dunes(vec2 w, float wide, float bend, float sweep, vec4 n_wide, vec4 n_mid, vec4 n_fine, float more, float px) {
	float s = (w.y + w.x * 0.22) / wide + (n_mid.r - 0.5) * bend + (n_wide.g - 0.5) * sweep;
	float f = fract(s);
	float ridge = smoothstep(0.30, 0.62, n_mid.a + (n_fine.g - 0.5) * 0.25 + more);
	float lee = smoothstep(0.50, 0.515, f) * (1.0 - smoothstep(0.52, 0.90, f));
	float sunny = smoothstep(0.10, 0.5, f) * (1.0 - step(0.5, f));
	float crest = 1.0 - smoothstep(0.0, 0.016 + px * 0.012, abs(f - 0.505));
	return vec2(1.0 + ridge * (sunny * 0.13 - lee * 0.24), crest * ridge * smoothstep(0.35, 0.6, n_fine.b + 0.1));
}

void fragment() {
	float px = max(fwidth(world.x), 0.0001);
	// Thin lines fade when the map is far away instead of shimmering.
	float near_view = 1.0 - smoothstep(1.4, 3.4, px);
	vec4 n_wide = texture(noise_tex, world / vec2(2300.0, 1150.0));
	vec4 n_mid = texture(noise_tex, world / vec2(610.0, 305.0) + 0.37);
	vec4 n_fine = texture(noise_tex, world / vec2(150.0, 75.0) + 0.71);
	vec2 t = tile_of(world);
	float outside = past_edge(t);
	// Which border is near: the sea past the upper edges, the desert past the lower ones.
	float north = max(max(-t.x, -t.y), 0.0);
	float south = outside * step(north, 0.001);
	// The desert comes a little way in: how far past the lower edges, below zero inside.
	float south_by = north > 0.0 ? -9.0 : max(t.x, t.y) - map_size;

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

	// A hill's low bank hangs below its edge.
	float hill = step(hills_from, here.r) * step(outside, 0.6);
	float bank_depth = -1.0;
	if (lvl < 1.5 && hill < 0.5 && outside < 0.6 && here.r > hills_from - 0.16) {
		for (int i = 1; i <= 5; i++) {
			float e = float(i) * HILL * 0.2;
			if (texture(land, place(t + shake - vec2(e / 48.0))).r > hills_from) {
				bank_depth = e;
				break;
			}
		}
	}

	vec2 uv = world / REPEAT;
	vec3 sand = texture(grounds, vec3(uv, SAND)).rgb;
	vec3 colour;
	// How much of this pixel is water: freed land's green leaves it alone.
	float watery = 0.0;
	if (depth >= 0.0) {
		// ---- A rock face. Its layers run level through the whole country.
		float v = clamp((LIFT_4 + 8.0 - foot) / CLIFF.y, 0.02, 0.98);
		float turn = rise_at(edge_at + tile_of(vec2(10.0, 0.0))) - rise_at(edge_at - tile_of(vec2(10.0, 0.0)));
		vec3 rock = texture(cliff_tex, vec2((world.x + turn * 14.0) / CLIFF.x, v)).rgb;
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
			colour = mix(colour, texture(grounds, vec3(uv, STEPPE)).rgb, steppe);
		}
		if (meadow > 0.0) {
			colour = mix(colour, texture(grounds, vec3(uv, MEADOW)).rgb * mix(vec3(1.0), vec3(0.93, 0.98, 0.95), smoothstep(0.75, 0.95, green)), meadow);
		}
		if (stony > 0.0) {
			colour = mix(colour, texture(grounds, vec3(uv, GRAVEL)).rgb, stony);
		}
		if (wood > 0.0) {
			colour = mix(colour, texture(grounds, vec3(uv, FOREST)).rgb, wood);
		}
		// A shade just outside the greener patches, so they sit on the sand like turf.
		float fringe = (smoothstep(0.592, 0.618, green) - meadow) * 0.14 + (smoothstep(0.435, 0.458, green) - steppe) * 0.07;
		fringe += max((1.0 - smoothstep(0.317, 0.335, soil.r + ragged * 0.12 + leaving * 0.4)) - wood, 0.0) * 0.16;
		colour *= 1.0 - max(fringe, 0.0);
		if (hill > 0.5 && !on_top) {
			colour = colour * vec3(1.07, 1.05, 1.0) + 0.012;
		}
		if (on_top) {
			colour = mix(colour, colour * vec3(1.08, 1.05, 1.0) + 0.02, (lvl - 1.0) * 0.33);
		} else if (lvl < 1.5) {
			// Scree under the cliffs, and the mountain's shade on the land to its right.
			float scree = smoothstep(1.10, 1.32, here.g + ragged * 0.3) * relief;
			colour = mix(colour, texture(grounds, vec3(uv, GRAVEL)).rgb * 0.98, scree * 0.85);
		}
		if (!on_top || lvl < 3.5) {
			float own = on_top ? lvl : 1.0;
			float cast = max(level_of(rise_at(g + shake - tile_of(vec2(13.0, -9.0)))), level_of(rise_at(g + shake - tile_of(vec2(26.0, -16.0))))) - own;
			colour *= mix(vec3(1.0), vec3(0.72, 0.68, 0.74), clamp(cast, 0.0, 1.0) * relief);
		}

		// ---- A hill's bank: the same ground falling away from the light, with rock breaking through here and there.
		if (bank_depth >= 0.0) {
			vec3 rock = texture(cliff_tex, vec2(world.x / CLIFF.x, 0.62 + bank_depth / CLIFF.y)).rgb;
			float bared = smoothstep(0.50, 0.56, n_mid.a * 0.5 + n_fine.g * 0.5);
			float fall = bank_depth / HILL;
			colour = mix(colour * mix(vec3(0.84, 0.82, 0.80), vec3(0.62, 0.58, 0.60), fall), rock * mix(1.0, 0.82, fall), bared * mix(0.25, 0.85, near_view));
			colour = ink_over(colour, (1.0 - step(HILL * 0.25, bank_depth)) * 0.30 * near_view);
			colour = ink_over(colour, step(HILL * 0.95, bank_depth) * 0.40 * near_view);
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
			vec3 earth = texture(cliff_tex, vec2(world.x / CLIFF.x * 1.3, 0.30 + 0.2 * n_fine.a)).rgb;
			water = mix(water, FOAM, (1.0 - smoothstep(0.0, 0.035, abs(bed - bank + 0.055 + 0.02 * sin(TIME * 1.4 + n_mid.b * 30.0)))) * 0.5 * (1.0 - wall));
			water = mix(water, water * 0.72, smoothstep(bank - 0.10, bank + 0.02, texture(feature, along(ft - vec2(17.0 / 48.0))).g * NEAR));
			water = mix(water, earth * mix(0.70, 0.98, wall_top), wall);
			colour = mix(colour, water, inside);
			watery = inside * (1.0 - wall);
			float line = 1.0 - smoothstep(0.010, 0.026 + px * 0.012, abs(bed - bank));
			colour = ink_over(colour, line * 0.8 * mix(0.5, 1.0, near_view));
			colour *= 1.0 - 0.10 * (1.0 - inside) * (1.0 - smoothstep(bank, bank + 0.12, bed));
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
			vec3 stone = texture(grounds, vec3(uv * 1.7, GRAVEL)).rgb;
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
		}
		if (road < half_w + 0.14 && over < 0.99) {
			float on = (1.0 - smoothstep(half_w - 0.012, half_w + 0.012, road)) * (1.0 - over);
			vec3 track = texture(grounds, vec3(uv * 1.3 + 0.17, SAND)).rgb * vec3(1.08, 1.055, 1.02);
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
		} else if (hill > 0.5) {
			float gx = texture(land, place(t + shake + tile_of(vec2(3.0, 0.0)))).r - here.r;
			float gy = texture(land, place(t + shake + tile_of(vec2(0.0, 3.0)))).r - here.r;
			float d = (here.r - hills_from) / max(length(vec2(gx, gy)) / 3.0, 0.00025);
			colour *= 1.0 + 0.06 * (1.0 - smoothstep(0.0, 9.0, d));
			colour = ink_over(colour, (1.0 - smoothstep(0.6, 1.4 + px, d)) * 0.22 * near_view * smoothstep(0.28, 0.45, n_fine.b + 0.1));
		}
	}

	// ---- The sea along the upper edges: a beach, breaking foam, then deep water.
	if (north > 0.0 && lvl < 1.5) {
		float coast = north + (n_wide.r - 0.5) * 1.1 + (n_mid.b - 0.5) * 1.0 + (n_fine.g - 0.5) * 0.14;
		float beach = smoothstep(0.25, 0.32, coast);
		vec3 strand = mix(sand * vec3(1.10, 1.08, 1.04), sand * vec3(0.84, 0.80, 0.74), smoothstep(1.02, 1.16, coast + 0.06 * sin(TIME * 0.7 + n_mid.a * 12.0)));
		colour = mix(colour, strand, beach);
		float lap = 1.22 + 0.06 * sin(TIME * 0.7 + n_mid.a * 12.0);
		float wet = smoothstep(lap - 0.012, lap + 0.012, coast);
		vec3 water = water_at(world * vec2(0.52, 0.62), smoothstep(lap, lap + 3.2, coast), WATER * vec3(1.05, 1.10, 1.06), mix(DEEP, SEA_DEEP, smoothstep(4.0, 12.0, coast)), 0.8, 1.0, near_view);
		// Two lines of surf that come in.
		for (int i = 0; i < 2; i++) {
			float at = lap + 0.10 + 0.9 * fract(0.5 * float(i) - TIME * 0.06 + n_wide.a * 2.0);
			float line = 1.0 - smoothstep(0.02, 0.07, abs(coast - at + (n_fine.r - 0.5) * 0.10));
			water = mix(water, FOAM, line * smoothstep(0.40, 0.52, n_mid.g + 0.05) * (1.0 - smoothstep(lap + 0.5, lap + 1.0, at)));
		}
		water = mix(water, FOAM, 1.0 - smoothstep(0.03, 0.09, coast - lap));
		colour = mix(colour, water, wet);
		colour = ink_over(colour, (1.0 - smoothstep(0.010, 0.030 + px * 0.01, abs(coast - lap))) * 0.35);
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
		float band = 1.0 - smoothstep(0.0, 0.16, d);
		colour *= 1.0 - band * 0.10;
		float dash = step(0.42, fract((t.x + t.y) * 2.2));
		float line = (1.0 - smoothstep(0.02, 0.045, d)) * dash;
		colour = mix(colour, mix(vec3(0.99, 0.94, 0.80), vec3(0.98, 0.78, 0.30), gold), line * mix(0.42, 0.85, gold) * mix(0.6, 1.0, near_view));
	}

	// ---- Far out the sea darkens and the desert fades into dust.
	if (outside > 6.0) {
		colour = north > 0.0 ? mix(colour, SEA_DEEP * 0.86, smoothstep(14.0, 60.0, north) * 0.7) : mix(colour, vec3(0.80, 0.66, 0.47), smoothstep(8.0, 40.0, outside) * 0.85);
	}

	// ---- Slow drifts of light and warmth, and cloud shadows passing.
	float cloud = texture(noise_tex, (world + TIME * vec2(11.0, 5.5)) / vec2(2600.0, 1300.0) + 0.5).g;
	colour *= 1.0 - 0.10 * smoothstep(0.56, 0.70, cloud);
	colour *= 1.0 + (n_wide.b - 0.5) * 0.12;
	// Times what the map is tinted by: evening and night fall over the land as over the trees.
	COLOR = vec4(colour * COLOR.rgb, 1.0);
}
