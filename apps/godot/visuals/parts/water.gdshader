shader_type canvas_item;
// The camp's stream and falls, moving. The water itself is painted on the ground; this lays drifting light over it where the mask
// (art/camp/water.webp: red the stream, green the falls) says there is water. One px of the mask is one world unit.

uniform float seconds = 0.0;
// How fast the ripples go down the picture: 1 for a stream; the sea's waves come in slowly, up to the beach.
uniform float flow = 1.0;
// The stream runs across the picture, from left to right.
uniform bool across = false;
uniform vec4 light : source_color = vec4(0.93, 0.98, 0.95, 1.0);
uniform vec4 dark : source_color = vec4(0.16, 0.36, 0.40, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec4 where = texture(TEXTURE, UV);
	// Nearly all of the picture is dry: it costs one look at the mask.
	if (where.r + where.g < 0.03) {
		discard;
	}
	vec2 at = UV / TEXTURE_PIXEL_SIZE;
	// The stream: short ripples lying across it, carried down the picture.
	float ripple = noise(vec2(at.x * 0.16 + sin(seconds * 0.4) * 0.3, at.y * 0.55 - seconds * 4.2 * flow)) * 0.65
			+ noise(vec2(at.x * 0.34, at.y * 1.1 - seconds * 6.4 * flow)) * 0.35;
	if (across) {
		// Seen from the side: short dashes that lie along it and run with it.
		ripple = noise(vec2(at.x * 0.10 - seconds * 2.6 * flow, at.y * 0.42 + sin(seconds * 0.5 + at.x * 0.05) * 0.4)) * 0.6
				+ noise(vec2(at.x * 0.19 - seconds * 4.4 * flow, at.y * 0.8)) * 0.4;
	}
	float glint = smoothstep(0.60, 0.70, ripple) * 0.55;
	float trough = smoothstep(0.40, 0.30, ripple) * 0.30;
	// The falls: long threads, much faster.
	float thread = noise(vec2(at.x * 0.85, at.y * 0.10 - seconds * 5.5)) * 0.6 + noise(vec2(at.x * 1.7, at.y * 0.22 - seconds * 9.0)) * 0.4;
	float white = smoothstep(0.52, 0.68, thread) * 0.75;
	float gap = smoothstep(0.42, 0.28, thread) * 0.34;
	float up = where.r * glint + where.g * white;
	float down = where.r * trough + where.g * gap;
	COLOR = vec4(mix(dark.rgb, light.rgb, up / max(up + down, 0.001)), clamp(up + down, 0.0, 1.0));
}
