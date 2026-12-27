shader_type canvas_item;
render_mode blend_mul, unshaded;
// The camp's light: the picture under it is multiplied by the hour's colour, except where the lamps reach (TEXTURE: how much, CampLight).
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 lamp : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform float lit = 0.0;
uniform float seconds = 0.0;

void fragment() {
	float reach = texture(TEXTURE, UV).r;
	// Flames are never quite still.
	float flicker = 0.94 + 0.04 * sin(seconds * 7.0 + UV.x * 40.0) + 0.02 * sin(seconds * 13.7 + UV.y * 60.0);
	COLOR = vec4(mix(tint.rgb, max(tint.rgb, lamp.rgb), clamp(reach * 1.25 * flicker, 0.0, 1.0) * lit), 1.0);
}
