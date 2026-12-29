class_name CampfireView
extends Control
## The Heroes page's picture: the heroes sit round the camp's fire at night. Those who have joined are lit by it, with their level; those still to
## come are shapes in the dark. A tap on one opens their page. Whoever can take a level has the green arrow over them.

signal picked(id: String)

const SCENE: Texture2D = preload("res://art/places/campfire.webp")
const SITTING := "res://art/heroes/sitting/%s.webp"
## The picture's part that shows: from this far down it, as wide as the page (shares of its height).
const TOP := 0.335
const FOOT := 0.985
## Where each sits, as shares of the page's width and the picture's height, back to front; how tall they are, as a share of its width; whether there
## is room for their name (the grid under the fire names everyone).
const SEATS: Array = [
	[Vector2(0.285, 0.592), 0.225, false], [Vector2(0.715, 0.592), 0.225, false],
	[Vector2(0.105, 0.628), 0.245, false], [Vector2(0.895, 0.628), 0.245, false],
	[Vector2(0.095, 0.768), 0.265, false], [Vector2(0.905, 0.768), 0.265, false],
	[Vector2(0.365, 0.872), 0.32, true], [Vector2(0.655, 0.872), 0.32, true],
	[Vector2(0.135, 0.957), 0.30, true], [Vector2(0.865, 0.957), 0.30, true],
]
const FIRE := Vector2(0.505, 0.625)
const LIT := Color(1.0, 0.95, 0.88)
const DARK := Color(0.10, 0.11, 0.2, 0.93)

var _glow := Control.new()
var _t := 0.0
var _light := _make_light()

## `cards` are HeroesModel.cards.
func _init(cards: Array) -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	var seats := SEATS
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.draw.connect(_draw_glow)
	# Those who are here sit nearest; the rarest first, so the front row is worth looking at.
	var order := cards.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var x := 0 if a["owned"] is Dictionary else 1
		var y := 0 if b["owned"] is Dictionary else 1
		return cards.find(a) < cards.find(b) if x == y else x < y)
	var used := seats.slice(maxi(0, seats.size() - order.size()))
	used.reverse()
	var folk: Array = []
	for i in mini(order.size(), used.size()):
		folk.append([used[i], order[i]])
	folk.reverse()
	for f: Array in folk:
		_seat(f[0], f[1])
	add_child(_glow)
	resized.connect(_layout)

func _seat(seat: Array, card: Dictionary) -> void:
	var id := String(card["id"])
	var owned: Variant = card["owned"]
	var one := Button.new()
	one.name = id
	one.focus_mode = Control.FOCUS_NONE
	one.mouse_filter = Control.MOUSE_FILTER_PASS
	one.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	one.tooltip_text = Loc.t("hero.%s.name" % id)
	for look in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		one.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	one.set_meta("seat", seat)
	var picture: Texture2D = load(SITTING % id) if ResourceLoader.exists(SITTING % id) else Picture.texture_of("heroes/" + id)
	one.set_meta("picture", picture)
	one.draw.connect(func() -> void:
		var down := one.button_pressed and one.is_hovered()
		var at := Rect2(Vector2.ZERO, one.size)
		one.draw_colored_polygon(MapOverlay._oval(Vector2(one.size.x * 0.5, one.size.y * 0.95), Vector2(one.size.x * 0.52, one.size.y * 0.09)), Color(0.05, 0.03, 0.04, 0.5))
		one.draw_texture_rect(picture, at, _flipped(seat, id), (LIT.darkened(0.2) if down else LIT) if owned is Dictionary else DARK))
	one.pressed.connect(func() -> void: picked.emit(id))
	add_child(one)
	var plate := UiKit.label(Loc.t("hero.%s.name" % id), 10.5, HudTheme.TEXT if owned is Dictionary else HudTheme.TEXT_SECOND, true)
	plate.add_theme_stylebox_override("normal", HudTheme.tag(HudTheme.px(5), HudTheme.px(0.5)))
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.name = "Plate"
	plate.visible = owned is Dictionary and bool(seat[2])
	one.add_child(plate)
	if owned is Dictionary:
		var badge := Panel.new()
		badge.name = "Level"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override("panel", HudTheme.round_style(Color("4a3522"), HeroPortrait.FRAMES[card["def"]["rarity"]], 22.0, 2.0))
		badge.size = Vector2.ONE * HudTheme.px(22)
		var number := UiKit.label(Fmt.amount(Fmt.lang(), owned["level"]), UiKit.SMALL, HudTheme.BUTTON_TEXT, true)
		number.set_anchors_preset(Control.PRESET_FULL_RECT)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_child(number)
		one.add_child(badge)
		if card["level_up"] == "":
			var arrow := HudIcon.new("upgrade", 25.0)
			arrow.name = "Arrow"
			arrow.size = Vector2.ONE * HudTheme.px(25)
			one.add_child(arrow)
		elif card["busy"]:
			var away := HudIcon.new("marches", 24.0)
			away.name = "Arrow"
			away.size = Vector2.ONE * HudTheme.px(24)
			one.add_child(away)
	else:
		var lock := HudIcon.new("lock", 22.0)
		lock.name = "Level"
		lock.size = Vector2.ONE * HudTheme.px(22)
		one.add_child(lock)

## Everyone looks a little toward the fire: those at its right are turned over.
static func _flipped(seat: Array, id: String) -> bool:
	var looks_right: bool = id in ["hill_commander", "iron_quartermaster", "line_breaker", "mountain_guide", "mountain_nurse", "radio_operator", "shepherd_lookout", "dock_foreman"]
	return looks_right and (seat[0] as Vector2).x > 0.5

func _picture_high() -> float:
	return size.x * SCENE.get_height() / SCENE.get_width()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and size.x > 0.0:
		custom_minimum_size.y = _picture_high() * (FOOT - TOP)

func _layout() -> void:
	var high := _picture_high()
	for c in get_children():
		if not c.has_meta("seat"):
			continue
		var one := c as Button
		var seat: Array = one.get_meta("seat")
		var tex := (one.get_meta("picture") as Texture2D).get_size()
		var tall: float = seat[1] * size.x
		one.size = Vector2(tall * tex.x / tex.y, tall)
		var foot := Vector2((seat[0] as Vector2).x * size.x, ((seat[0] as Vector2).y - TOP) * high)
		one.position = foot - Vector2(one.size.x * 0.5, one.size.y)
		var plate := one.get_node("Plate") as Label
		plate.reset_size()
		# A long name on the page's edge stays on the page.
		var x := clampf(one.position.x + (one.size.x - plate.size.x) * 0.5, 4.0, size.x - plate.size.x - 4.0) - one.position.x
		plate.position = Vector2(x, one.size.y - HudTheme.px(4.0))
		var level := one.get_node("Level") as Control
		level.position = Vector2(one.size.x * 0.5 + tall * 0.16, tall * 0.0)
		if one.has_node("Arrow"):
			(one.get_node("Arrow") as Control).position = Vector2(one.size.x * 0.5 - tall * 0.16 - HudTheme.px(25), -HudTheme.px(2))

func _draw() -> void:
	var tex := SCENE.get_size()
	draw_texture_rect_region(SCENE, Rect2(Vector2.ZERO, Vector2(size.x, _picture_high() * (FOOT - TOP))), Rect2(0.0, tex.y * TOP, tex.x, tex.y * (FOOT - TOP)))
	# Its foot goes into the page's dark.
	var h := size.y * 0.07
	for i in 8:
		draw_rect(Rect2(0.0, size.y - h * (i + 1) / 8.0, size.x, h / 8.0 + 1.0), Color(0.09, 0.055, 0.03, (8 - i) / 9.0))

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_glow.queue_redraw()

## The fire's light comes and goes on everyone, and sparks rise from it.
func _draw_glow() -> void:
	var at := Vector2(FIRE.x * size.x, (FIRE.y - TOP) * _picture_high())
	var beat := 0.5 + 0.22 * sin(_t * 7.3) * sin(_t * 3.1) + 0.1 * sin(_t * 17.0)
	var r := size.x * (0.46 + 0.03 * sin(_t * 5.0))
	_glow.draw_texture_rect(_light, Rect2(at - Vector2(r, r * 0.8), Vector2(r * 2.0, r * 1.6)), false, Color(1.0, 0.55, 0.2, 0.34 * beat))
	for i in 12:
		var f := fposmod(_t * (0.22 + 0.05 * (i % 4)) + i * 0.137, 1.0)
		var p := at + Vector2(sin(_t * 1.7 + i * 2.1) * size.x * 0.05 * (0.4 + f) + (i - 6) * size.x * 0.006, -f * size.x * 0.42)
		_glow.draw_circle(p, HudTheme.px(1.5) * (1.0 - f * 0.6), Color(1.0, 0.62, 0.22, (1.0 - f) * 0.9))

static func _make_light() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t
