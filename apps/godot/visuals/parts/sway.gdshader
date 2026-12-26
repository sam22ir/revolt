shader_type canvas_item;
// Moves the cloth of a painted building in the wind: inside each box (centre and half size, as shares of the picture) the picture is
// pushed a little, most in the middle and not at all at the edge, so posts and walls keep still and no seam shows.

uniform vec4 boxes[6];
uniform vec2 push = vec2(0.0);
uniform float seconds = 0.0;
// The colour the picture is tinted with. In fragment(), COLOR already has the unmoved picture in it.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 moved = vec2(0.0);
	for (int i = 0; i < 6; i++) {
		if (boxes[i].z <= 0.0) {
			continue;
		}
		vec2 p = (UV - boxes[i].xy) / boxes[i].zw;
		float inside = clamp(1.0 - dot(p, p), 0.0, 1.0);
		float gust = 0.65 + 0.35 * sin(seconds * 0.55 + float(i));
		float wave = seconds * 2.3 + p.x * 2.6 + float(i) * 1.7;
		moved += vec2(cos(wave * 0.8) * 0.45, sin(wave)) * inside * gust;
	}
	COLOR = tint * texture(TEXTURE, UV + moved * push);
}
