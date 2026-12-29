class_name BattleHud
extends Control
## Over the fight: each side with its face, its name and how many still stand, on a bar that shrinks towards its own edge; the name of the
## place as it opens; and the shouts. The two sides stand as they do on the field, so it does not mirror; the words in it read their own way.

const OURS := Color("e0a233")
const THEIRS := Color("b8402c")
const HIGH := 62.0

var _title := UiKit.label("", UiKit.BIG + 8.0, Color("fff3d2"), true)
var _shout := UiKit.label("", UiKit.BIG + 16.0, HudTheme.GOLD, true)
var _skip := UiKit.label("", UiKit.SMALL + 1.0, Color(1, 1, 1, 0.8), true)
var _names: Array[Label] = []
var _counts: Array[Label] = []
var _faces: Array[Texture2D] = [null, null]
var _part: Array[float] = [1.0, 1.0]
## The bar behind each bar, that follows it down slowly.
var _trail: Array[float] = [1.0, 1.0]
var _said := ""
var _tween: Tween

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	for i in 2:
		var name_ := UiKit.label("", UiKit.SMALL + 1.0, Color("fff3d2"), true)
		var count := UiKit.label("", UiKit.BODY + 1.0, Color.WHITE, true)
		for l: Label in [name_, count]:
			_outlined(l, 3.0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			l.clip_text = true
			add_child(l)
		_names.append(name_)
		_counts.append(count)
	for l: Label in [_title, _shout, _skip]:
		_outlined(l, 6.0 if l != _skip else 3.0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if l != _skip else TextServer.AUTOWRAP_OFF
		add_child(l)
	resized.connect(_place)

static func _outlined(l: Label, wide: float) -> void:
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.03, 0.95))
	l.add_theme_constant_override("outline_size", roundi(HudTheme.px(wide)))

func open(plan: Dictionary) -> void:
	var foe := String(plan["foe_kind"])
	_names[0].text = Loc.t("hero.%s.name" % plan["hero"]) if String(plan["hero"]) != "" else Loc.t("fight.ours")
	_names[1].text = Loc.t("fight.theirs") if String(plan["sweep"]) != "" or bool(plan["raid"]) else Loc.t("npc.%s.name" % foe)
	_faces[0] = HudIcon.load_texture("hero_" + String(plan["hero"])) if String(plan["hero"]) != "" else HudIcon.load_texture("troop_infantry")
	_faces[1] = HudIcon.load_texture("npc_" + foe)
	_part = [1.0, 1.0]
	_trail = [1.0, 1.0]
	_title.text = Loc.t("fight.place." + String(plan["place"]))
	_skip.text = Loc.t("fight.skip")
	_shout.text = ""
	_said = ""
	_title.modulate.a = 0.0
	visible = true
	modulate.a = 1.0
	_place()
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_title, "modulate:a", 1.0, 0.3)
	_tween.tween_interval(1.25)
	_tween.tween_property(_title, "modulate:a", 0.0, 0.35)

## How many still stand, of how many.
func set_numbers(ours: int, ours_all: int, theirs: int, theirs_all: int, delta: float) -> void:
	var lang := Fmt.lang()
	_counts[0].text = Fmt.amount(lang, ours)
	_counts[1].text = Fmt.amount(lang, theirs)
	_part = [float(ours) / maxi(ours_all, 1), float(theirs) / maxi(theirs_all, 1)]
	for i in 2:
		_trail[i] = move_toward(_trail[i], _part[i], delta * 0.35)
	queue_redraw()

## A word over the fight, once.
func shout(text: String) -> void:
	if text == _said:
		return
	_said = text
	_shout.text = text
	_shout.pivot_offset = _shout.size * 0.5
	_shout.scale = Vector2.ONE * 1.7
	_shout.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_shout, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_shout, "modulate:a", 1.0, 0.1)
	t.tween_interval(0.75)
	t.tween_property(_shout, "modulate:a", 0.0, 0.3)

## The result's card is coming: the place's words go.
func end() -> void:
	create_tween().tween_property(_skip, "modulate:a", 0.0, 0.2)

func _place() -> void:
	_skip.modulate.a = 1.0
	var half := size.x * 0.5
	var face := HudTheme.px(HIGH)
	var pad := HudTheme.px(8)
	var top := HudTheme.px(12)
	for i in 2:
		var x := pad + face + HudTheme.px(6) if i == 0 else half + HudTheme.px(12)
		var wide := half - face - HudTheme.px(6) - pad - HudTheme.px(12)
		_names[i].position = Vector2(x, top)
		_names[i].size = Vector2(wide, HudTheme.px(20))
		# A long name is written smaller, not cut.
		var full := UiKit.SMALL + 1.0
		var needs := _names[i].get_theme_font("font").get_string_size(_names[i].text, HORIZONTAL_ALIGNMENT_LEFT, -1, HudTheme.font(full)).x + HudTheme.px(4)
		_names[i].add_theme_font_size_override("font_size", HudTheme.font(maxf(8.5, full * minf(1.0, wide / needs))))
		_counts[i].position = Vector2(x, top + HudTheme.px(38))
		_counts[i].size = Vector2(wide, HudTheme.px(24))
	_title.position = Vector2(HudTheme.px(16), size.y * 0.22)
	_title.size = Vector2(size.x - HudTheme.px(32), HudTheme.px(80))
	_shout.position = Vector2(HudTheme.px(10), size.y * 0.27)
	_shout.size = Vector2(size.x - HudTheme.px(20), HudTheme.px(90))
	_skip.position = Vector2(0, size.y - HudTheme.px(40))
	_skip.size = Vector2(size.x, HudTheme.px(24))
	queue_redraw()

func _draw() -> void:
	var half := size.x * 0.5
	var face := HudTheme.px(HIGH)
	var pad := HudTheme.px(8)
	var top := HudTheme.px(10)
	# A shade behind it all, so it reads on sand and on night alike.
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, face * 1.9), Vector2(0, face * 1.9)]), PackedColorArray([Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0)]))
	for i in 2:
		var c := OURS if i == 0 else THEIRS
		var x := pad + face * 0.8 if i == 0 else half + HudTheme.px(9)
		var bar := Rect2(x, top + HudTheme.px(23), half - pad - face * 0.8 - HudTheme.px(9), HudTheme.px(14))
		draw_style_box(HudTheme.flat(Color(0.08, 0.05, 0.03, 0.92), 6.0, Color(1, 0.93, 0.78, 0.75), 1.4), bar)
		var inner := bar.grow(-HudTheme.px(2.2))
		for layer: Array in [[_trail[i], Color(1.0, 0.95, 0.85, 0.75)], [_part[i], c]]:
			var wide := inner.size.x * float(layer[0])
			if wide > 1.0:
				# Each shrinks towards its own edge of the screen.
				draw_rect(Rect2(inner.position.x if i == 0 else inner.end.x - wide, inner.position.y, wide, inner.size.y), layer[1])
		if _part[i] > 0.02:
			var lit := inner.size.x * _part[i]
			draw_rect(Rect2(inner.position.x if i == 0 else inner.end.x - lit, inner.position.y, lit, inner.size.y * 0.38), Color(1, 1, 1, 0.28))
		var mid := Vector2(pad + face * 0.5 if i == 0 else size.x - pad - face * 0.5, top + face * 0.5)
		draw_circle(mid, face * 0.5 + HudTheme.px(1), Color(0.08, 0.05, 0.03))
		draw_circle(mid, face * 0.5 - HudTheme.px(1), c)
		draw_circle(mid, face * 0.5 - HudTheme.px(4), Color("3a2a1c"))
		if _faces[i] != null:
			_disc(_faces[i], mid, face * 0.5 - HudTheme.px(4.5), i == 0 and _names[0].text != Loc.t("fight.ours"))

## A picture cut to a circle; a portrait by its upper part, where the face is.
func _disc(picture: Texture2D, mid: Vector2, r: float, portrait: bool) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var s := picture.get_size()
	var side := minf(s.x, s.y)
	for i in 32:
		var d := Vector2.from_angle(TAU * i / 32.0)
		pts.append(mid + d * r)
		uvs.append((Vector2(s.x * 0.5, side * 0.44) + d * side * 0.42) / s if portrait else Vector2(0.5, 0.5) + d * 0.52)
	draw_polygon(pts, PackedColorArray([Color.WHITE]), uvs, picture)
