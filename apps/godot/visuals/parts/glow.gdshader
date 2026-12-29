shader_type canvas_item;
render_mode blend_add, unshaded;
// The warm haze round each lamp at night, over night.gdshader.
uniform float lit = 0.0;
uniform float seconds = 0.0;

void fragment() {
	float reach = texture(TEXTURE, UV).r;
	float core = reach * reach * reach;
	if (core < 0.01) {
		discard;
	}
	float flicker = 0.92 + 0.05 * sin(seconds * 7.0 + UV.x * 40.0) + 0.03 * sin(seconds * 13.7 + UV.y * 60.0);
	COLOR = vec4(vec3(1.0, 0.58, 0.22) * core * 0.42 * lit * flicker, 1.0);
}
