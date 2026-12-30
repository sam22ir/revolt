shader_type canvas_item;
// The shape of a picture in one colour: the lit edge round the chosen building (CampSpotlight).

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR = vec4(tint.rgb, texture(TEXTURE, UV).a * tint.a);
}
