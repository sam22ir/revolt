// The world map's land (docs/world-map.md): painted grounds that meet along ragged edges, mountains that climb in terraces of layered
// rock, running rivers with stone bridges, pools, roads, and the country's borders: the sea along the upper edges and the lower right
// one, the desert along the lower left one. Three lands meet on it (LandField), each with its own grounds and rock. Everything is read from two small fields over the map (GroundField) and shaken by noise, so no tile shows.
// Lengths are world px unless said otherwise.
// Three shaders are made of it: map_ground.gdshader draws all of it; map_ground_bake.gdshader (BAKE) paints what stands still into a tile, once;
// map_ground_live.gdshader draws such tiles and adds what moves (GroundSurface). What a pixel of a tile still needs is in its alpha: 1 nothing,
// SEA_MARK the sea or the lagoon, between them the ripples of a river (down to 1 - RIVER_MARK) or of a pool (1 - POOL_MARK).

// Per tile: r height (hills, woods), g the mountains' terraces (1 low land .. 4), b fertility, a rocks (above 0.5) or grove (below).
uniform sampler2D land : filter_linear, repeat_disable;
// Distances in tiles: r road, g river (both over NEAR), b pool (over FAR).
uniform sampler2D feature : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray grounds : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray cliff_tex : filter_linear_mipmap, repeat_enable;
// Which land a place is (LandField): r the share of Lanrei, g of Cimarela, the rest Tamoura; b how far inside the lagoon, 0.5 on its shore.
uniform sampler2D lands : filter_linear, repeat_disable;
// Per tile: r the region (id / 255), g 1 where it is liberated.
uniform sampler2D regions : filter_nearest, repeat_disable;
uniform float map_size = 64.0;
uniform float hills_from = 0.58;
// The coast's waves for this map (Coast.phases): the edge along x, then the edge along y.
uniform vec3 coast_x = vec3(0.0);
uniform vec3 coast_y = vec3(0.0);
// The points the regions grew from, in tiles, `region_n` x `region_n` of them: the far view's borders are drawn from these.
uniform sampler2D region_sites : filter_nearest, repeat_disable;
uniform float region_n = 0.0;
uniform float region_cell = 32.0;
// 0 near the land, 1 where the map is a drawn chart of the whole country (WarMap.share).
uniform float far = 0.0;
// Mist in the low land at daybreak, 0 to 1.
uniform float mist = 0.0;
// Slices of `grounds`, KINDS for each land (tools/blender/world_land.py, COLOURS).
const float SAND = 0.0;
const float STEPPE = 1.0;
const float MEADOW = 2.0;
const float FOREST = 3.0;
const float GRAVEL = 4.0;
const float KINDS = 6.0;
const float LAGOON_SHORE = 8.0;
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

const float SEA_MARK = 0.2;
const float RIVER_MARK = 0.4;
const float POOL_MARK = 0.2;
#ifdef BAKE
#define CLOCK 0.0
#else
#define CLOCK TIME
#endif

varying vec2 world;
// What the map is tinted by (a fragment's own COLOR has the tile's picture in it).
varying vec4 tint;

void vertex() {
	world = VERTEX;
	tint = COLOR;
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

// How far the land reaches out past the edges with sea here, in tiles (Coast.out).
float coast_out(vec2 t) {
	float right = t.x - map_size;
	bool on_x = -t.y > max(-t.x, right);
	float along = on_x ? t.x : t.y;
	vec3 p = on_x ? coast_x : coast_y + (right > 0.0 ? 2.1 : 0.0);
	float v = sin(along * 0.105 + p.x) + 0.62 * sin(along * 0.27 + p.y) + 0.26 * sin(along * 0.63 + p.z);
	return clamp(1.3 + 2.0 * v, 0.0, 5.2) * smoothstep(2.0, 14.0, along) * (on_x ? smoothstep(2.0, 14.0, map_size - along) : 1.0);
}

// The hills' own height, 0 to 1, with a round shoulder.
float mound(vec2 t) {
	return smoothstep(hills_from - 0.10, hills_from + 0.09, texture(land, place(t)).r);
}

vec3 ink_over(vec3 c, float amount) {
	return mix(c, c * 0.22 + INK * 0.75, clamp(amount, 0.0, 1.0));
}

// The drawn ripples that move over water `c`. `calm` spreads them out (the open sea).
vec3 rippled(vec3 c, vec2 w, float speed, float calm, float near_view) {
	float a = texture(noise_tex, vec2(w.x / 210.0 + CLOCK * 0.010 * speed, w.y / 62.0 - CLOCK * 0.022 * speed)).r;
	float b = texture(noise_tex, vec2(w.x / 173.0 - w.y / 900.0 - CLOCK * 0.013 * speed, w.y / 54.0 - CLOCK * 0.015 * speed) + 0.43).g;
	// Where the wind ruffles the open water: slow patches, so no pattern repeats.
	float ruffled = 1.0;
	float gust = 0.5;
	if (calm > 0.0) {
		vec4 wind = texture(noise_tex, vec2(w.x / 1370.0 + CLOCK * 0.002, w.y / 730.0) + 0.19);
		ruffled = mix(1.0, smoothstep(0.50, 0.66, wind.b), calm);
		gust = wind.a;
	}
	float ripple = abs(a - b);
	c *= 1.0 + 0.09 * (a + b - 1.0) + 0.16 * calm * (gust - 0.5);
	c = mix(c, FOAM, (1.0 - smoothstep(0.010, 0.030, ripple)) * smoothstep(0.52, 0.62, a) * 0.50 * near_view * ruffled * (1.0 - 0.35 * calm));
	c = mix(c, c * 0.76, (1.0 - smoothstep(0.010, 0.03, abs(ripple - 0.10))) * smoothstep(0.48, 0.60, b) * 0.35 * near_view * mix(1.0, 0.5 + 0.5 * ruffled, calm));
	return c;
}

// Running or lapping water: colour by depth, with its ripples (a tile leaves them to the live shader).
vec3 water_at(vec2 w, float deep, vec3 shallow, vec3 far_down, float speed, float calm, float near_view) {
	vec3 c = mix(shallow, far_down, deep);
#ifndef BAKE
	c = rippled(c, w, speed, calm, near_view);
#endif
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

// The sea and the lagoon over the land `colour`: a beach, breaking foam, then deep water. `coast` is how far out from the first sand, in tiles, and
// `cape` how much the land breaks off in rock here. Returns the colour, and how wet it is.
struct Shore {
	float coast;
	float open_sea;
	float inland;
	float cape;
};

Shore shore_at(vec2 t, float north, float lagoon, vec4 n_wide, vec4 n_mid, vec4 n_fine) {
	Shore s;
	float reach = north > 0.0 ? coast_out(t) : 0.0;
	s.open_sea = north > 0.0 ? north - reach + (n_wide.r - 0.5) * 1.1 + (n_mid.b - 0.5) * 1.0 + (n_fine.g - 0.5) * 0.14 : -99.0;
	s.inland = lagoon + 1.22 + (n_mid.b - 0.5) * 0.7 + (n_fine.g - 0.5) * 0.14;
	s.coast = max(s.open_sea, s.inland);
	reach = s.open_sea > s.inland ? reach : 0.0;
	// On a cape the land breaks off in rock instead of running out into sand.
	s.cape = smoothstep(2.4, 3.6, reach + (n_mid.g - 0.5) * 1.4);
	return s;
}

float lap_at(vec4 n_mid) {
	return 1.22 + 0.06 * sin(CLOCK * 0.7 + n_mid.a * 12.0);
}

float wet_at(Shore s, float lap) {
	return smoothstep(lap - 0.012, lap + 0.012, s.coast);
}

// Which land this is, 0 Tamoura, 1 Lanrei, 2 Cimarela. The border frays: tongues and patches of one land lie in the other.
float country_at(vec2 t, vec4 n_mid, vec4 n_fine) {
	vec2 frayed = texture(lands, along(t + (n_mid.rg - 0.5) * 3.4 + (n_fine.rg - 0.5) * 0.9)).rg + vec2(n_mid.b - 0.5, n_mid.a - 0.5) * 0.42;
	float first = 1.0 - frayed.r - frayed.g + (n_fine.b - 0.5) * 0.3;
	return first > max(frayed.r, frayed.g) ? 0.0 : (frayed.r > frayed.g ? 1.0 : 2.0);
}

// How far inside the lagoon, in tiles.
float lagoon_at(vec2 t, vec4 n_fine) {
	return (texture(lands, along(t + (n_fine.ba - 0.5) * 0.5)).b - 0.5) * 2.0 * LAGOON_SHORE;
}

vec3 sea_over(vec3 colour, vec2 w, vec2 t, Shore s, float lap, float wet, float px, float near_view, vec4 n_wide, vec4 n_mid, vec4 n_fine) {
	float palms = smoothstep(0.25, 0.75, texture(lands, along(t)).g);
	vec3 shallow_sea = mix(WATER * vec3(1.05, 1.10, 1.06), vec3(0.46, 0.84, 0.78), palms);
	vec3 deep_sea = mix(DEEP, vec3(0.13, 0.55, 0.62), palms);
	float coast = s.coast;
	vec3 water = water_at(w * vec2(0.52, 0.62), smoothstep(lap, lap + 3.2, coast), shallow_sea, mix(mix(deep_sea, shallow_sea, 0.35 * step(s.open_sea, s.inland) * palms), SEA_DEEP, smoothstep(4.0, 12.0, s.open_sea) * (1.0 - 0.45 * palms)), 0.8, 1.0, near_view);
	if (coast < lap + 1.4) {
		// Two lines of surf that come in.
		for (int i = 0; i < 2; i++) {
			float at = lap + 0.10 + 0.9 * fract(0.5 * float(i) - CLOCK * 0.06 + n_wide.a * 2.0);
			float line = 1.0 - smoothstep(0.02, 0.07, abs(coast - at + (n_fine.r - 0.5) * 0.10));
			water = mix(water, FOAM, line * smoothstep(0.40, 0.52, n_mid.g + 0.05) * (1.0 - smoothstep(lap + 0.5, lap + 1.0, at)));
		}
		water = mix(water, FOAM, 1.0 - smoothstep(0.03, 0.09, coast - lap));
		// Rocks stand in the water off a cape, with the sea white round them.
		float skerry = smoothstep(0.63, 0.66, n_fine.a * 0.6 + n_mid.b * 0.4) * s.cape * (1.0 - smoothstep(lap + 0.2, lap + 0.9, coast));
		water = mix(water, FOAM, smoothstep(0.58, 0.63, n_fine.a * 0.6 + n_mid.b * 0.4) * s.cape * (1.0 - smoothstep(lap + 0.3, lap + 1.1, coast)) * 0.7);
		if (skerry > 0.0) {
			water = mix(water, textureLod(cliff_tex, vec3(w.x / CLIFF.x, 0.4 + n_fine.b * 0.2, country_at(t, n_mid, n_fine)), 0.0).rgb * 0.86, skerry);
		}
	}
	colour = mix(colour, water, wet);
	return ink_over(colour, (1.0 - smoothstep(0.010, 0.030 + s.cape * 0.035 + px * 0.01, abs(coast - lap))) * mix(0.35, 0.85, s.cape));
}

// The slow drifts of light over everything.
float drift_of(vec4 n_wide) {
	return 1.0 + (n_wide.b - 0.5) * 0.12;
}

// Sand blowing low over the desert, in long veils.
vec3 dust_over(vec3 colour, vec2 w, float south_by, vec4 n_wide) {
	float dusty = smoothstep(-1.0, 4.0, south_by) * (1.0 - far) * (1.0 - smoothstep(8.0, 40.0, south_by) * 0.85);
	if (dusty > 0.01) {
		float veil = texture(noise_tex, vec2(w.x / 1150.0 - CLOCK * 0.055 + w.y / 2600.0, w.y / 210.0 + n_wide.r * 0.6)).b;
		float grains = texture(noise_tex, vec2(w.x / 260.0 - CLOCK * 0.30, w.y / 40.0)).r;
		colour = mix(colour, vec3(0.93, 0.80, 0.60), smoothstep(0.54, 0.72, veil) * (0.55 + 0.45 * grains) * dusty * 0.34);
	}
	return colour;
}

// Mist lies in the low land (`height`) and along the water (`river`, in tiles) at daybreak, and the first sun takes it away. `share`: how much
// of it this place gets.
vec3 mist_over(vec3 colour, vec2 w, float height, float river, float share) {
	float drift = texture(noise_tex, (w + CLOCK * vec2(9.0, 2.0)) / vec2(1500.0, 620.0)).r * 0.62 + texture(noise_tex, (w - CLOCK * vec2(6.0, 0.0)) / vec2(520.0, 230.0) + 0.3).g * 0.38;
	float low = 1.0 - smoothstep(0.42, 0.64, height);
	low = max(low, (1.0 - smoothstep(0.3, 1.0, river * NEAR + step(0.999, river))) * 0.8);
	return mix(colour, vec3(0.93, 0.92, 0.90), smoothstep(0.40, 0.62, drift) * low * mist * 0.46 * (1.0 - far) * share);
}

// Far out the sea darkens.
vec3 far_sea(vec3 colour, float north) {
	return mix(colour, SEA_DEEP * 0.86, smoothstep(14.0, 60.0, north) * 0.7);
}

// Cloud shadows passing.
float cloud_at(vec2 w) {
	return 1.0 - 0.17 * smoothstep(0.54, 0.66, texture(noise_tex, (w + CLOCK * vec2(11.0, 5.5)) / vec2(2600.0, 1300.0) + 0.5).g) * (1.0 - far);
}

