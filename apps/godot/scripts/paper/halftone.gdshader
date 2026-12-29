shader_type canvas_item;
// A picture as a cheap press prints it: ink in dots on the paper's colour.
uniform vec3 ink : source_color = vec3(0.13, 0.10, 0.08);
uniform vec3 paper : source_color = vec3(0.90, 0.86, 0.76);
uniform float dots = 150.0;
uniform float aspect = 1.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float g = dot(c.rgb, vec3(0.30, 0.59, 0.11));
	g = clamp((g - 0.5) * 1.35 + 0.56, 0.0, 1.0);
	vec2 at = vec2(UV.x, UV.y * aspect) * dots;
	at = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * at;
	float d = length(fract(at) - 0.5);
	float r = sqrt(1.0 - g) * 0.74;
	float soft = fwidth(d) * 1.1;
	float dot_ink = 1.0 - smoothstep(r - soft, r + soft, d);
	float mixed = mix(1.0 - g, dot_ink, 0.55);
	COLOR = vec4(mix(paper, ink, clamp(mixed, 0.0, 1.0)), c.a * COLOR.a);
}
