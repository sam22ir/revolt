class_name TitleMark
extends VBoxContainer
## The game's mark on the launch screen: the emblem (art/brand/emblem.png, tools/emblem.py), the name in gold, and the line under it between
## two short rules. The name is text from the locales, so it changes in one place.

const EMBLEM := "res://art/brand/emblem.png"
const CREAM := Color("f6e8c8")
const INK := Color("2a190d")
const GILT := "shader_type canvas_item;
uniform float height = 60.0;
varying float y;
void vertex() { y = VERTEX.y; }
void fragment() {
	// The letters are light and their outline dark: only the letters are gilded.
	float k = clamp(y / height, 0.0, 1.0);
	vec3 gold = k < 0.56 ? mix(vec3(1.0, 0.96, 0.80), vec3(0.98, 0.80, 0.40), k / 0.56) : mix(vec3(0.86, 0.56, 0.17), vec3(1.0, 0.84, 0.47), (k - 0.56) / 0.44);
	COLOR.rgb = mix(COLOR.rgb, gold, smoothstep(0.45, 0.7, dot(COLOR.rgb, vec3(0.333))));
}"

var _halo := TextureRect.new()
var _emblem := TextureRect.new()
var _name := UiKit.label("", 46.0, CREAM, true)
var _tagline := UiKit.label("", UiKit.BODY + 2.0, CREAM, true)
var _t := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_emblem.texture = load(EMBLEM)
	_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_emblem.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The light behind it reaches out of its own box.
	_halo.texture = ShotLayer.soft()
	_halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_halo.show_behind_parent = true
	_halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_halo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_emblem.add_child(_halo)
	add_child(_emblem)
	for l: Label in [_name, _tagline]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", roundi(HudTheme.px(7) if l == _name else HudTheme.px(4)))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", roundi(HudTheme.px(3) if l == _name else HudTheme.px(1)))
	var gilt := ShaderMaterial.new()
	gilt.shader = Shader.new()
	gilt.shader.code = GILT
	_name.material = gilt
	add_child(_name)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	row.add_child(_rule())
	row.add_child(_tagline)
	row.add_child(_rule())
	add_child(row)
	fit(false)

func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = HudTheme.GOLD
	r.custom_minimum_size = Vector2(HudTheme.px(18), maxf(2.0, HudTheme.px(1.5)))
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## A short screen (a tablet, a foldable) has less sky: the mark is smaller there.
func fit(small: bool) -> void:
	var side := HudTheme.px(66.0 if small else 90.0)
	_emblem.custom_minimum_size = Vector2(side, side)
	_halo.offset_left = -side * 0.7
	_halo.offset_top = -side * 0.7
	_halo.offset_right = side * 0.7
	_halo.offset_bottom = side * 0.7
	_emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var size_ := HudTheme.font(38.0 if small else 46.0)
	_name.add_theme_font_size_override("font_size", size_)
	(_name.material as ShaderMaterial).set_shader_parameter("height", size_ * 1.45)
	add_theme_constant_override("separation", -roundi(HudTheme.px(7)))

func set_words(title: String, tagline: String) -> void:
	# Latin letters are spaced and raised like a carved name; Arabic letters hold hands and must not be pulled apart.
	var latin := title.to_upper() != title.to_lower()
	_name.text = title.to_upper() if latin else title
	var font := FontVariation.new()
	font.base_font = load(UiKit.BOLD)
	font.spacing_glyph = roundi(HudTheme.px(3)) if latin else 0
	_name.add_theme_font_override("font", font)
	_tagline.text = tagline

func name_text() -> String:
	return _name.text

func tagline_text() -> String:
	return _tagline.text

func _process(delta: float) -> void:
	_t += delta
	_halo.modulate = Color(1.0, 0.78, 0.36, 0.34 + 0.1 * sin(_t * 1.4))
