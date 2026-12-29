class_name BattleScene
extends Control
## The fight behind a battle report, played over the whole screen in about ten seconds (BattleModel) on one of eight grounds (BattlePlaces):
## the two sides come on, the two who lead meet in front, stones and torches fly, the ground shakes, some fall, a gate gives way to a
## victory, one side leaves and the other's flag goes up. Then what it cost, in words, and the way back to the camp or on to the full
## report. A tap skips to the end. No weapon, wound or face is drawn (GDD sections 6 and 7).

signal closed
signal report_requested(id: String)

## The figures are nearer than in the camp.
const FIGURE_SCALE := FigureLibrary.SCALE * 2.35
## How far down the screen the middle of the view shows.
const LOOK_Y := 0.46
const RUN_FPS := 13.0
const PUFF_S := 1.5
const DUST := Color(0.80, 0.66, 0.48)
const FIRE := Color(1.0, 0.62, 0.22)
## The fight slows for a breath as it is decided.
const SLOW_FROM := 0.5
const SLOW := 0.4
const NIGHT := Color(0.40, 0.48, 0.74)

var _plan: Dictionary = {}
var _place: Dictionary = {}
var _world := Vector2(768.0, 1152.0)
var _id := ""
var _seconds := 0.0
## Held while a fight shows: a picture nobody holds is gone before it is drawn.
var _field: Texture2D
var _puff := CampLife.puff_texture()
var _cloud: Texture2D
var _picture := Control.new()
## Fire and flashes, added to the light of the picture.
var _lights := Control.new()
var _hud := BattleHud.new()
var _card := PanelContainer.new()
var _title := UiKit.label("", UiKit.BIG + 6.0, HudTheme.BUTTON_TEXT, true)
var _words := UiKit.label("", UiKit.BODY + 1.0, HudTheme.TEXT, false, true)
var _home := UiKit.primary_button("")
var _more := Button.new()
var _over := false
var _charged := false
var _blown := 0

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	for layer: Control in [_picture, _lights]:
		layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		# The field is a picture: it does not mirror.
		layer.layout_direction = Control.LAYOUT_DIRECTION_LTR
		add_child(layer)
	_picture.draw.connect(_draw_fight)
	_lights.draw.connect(_draw_lights)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lights.material = add
	add_child(_hud)
	_card.add_theme_stylebox_override("panel", HudTheme.sheet())
	_card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_left = 20.0
	_card.offset_right = -20.0
	_card.offset_bottom = -28.0
	add_child(_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	_card.add_child(column)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	column.add_child(_words)
	_home.focus_mode = Control.FOCUS_NONE
	_home.pressed.connect(func() -> void:
		close()
		closed.emit())
	column.add_child(_home)
	_more.focus_mode = Control.FOCUS_NONE
	HudTheme.dress(_more, "wood")
	_more.pressed.connect(func() -> void:
		var id := _id
		close()
		report_requested.emit(id))
	column.add_child(_more)
	gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not _over:
			_seconds = maxf(_seconds, float(_plan.get("end_at", 0.0))))

## Plays a report's fight on the land it was fought on (BattlePlaces.of's `land`). Returns false when it has none to show.
func open(report: Dictionary, land: Dictionary = {}) -> bool:
	_plan = BattleModel.plan(report, land)
	if _plan.is_empty():
		return false
	_id = String(report["id"])
	_place = BattlePlaces.PLACES[_plan["place"]]
	_world = BattlePlaces.world(_plan["place"])
	_seconds = 0.0
	_over = false
	_charged = false
	_blown = 0
	_card.visible = false
	var path := BattlePlaces.path(_plan["place"])
	_field = load(path) if ResourceLoader.exists(path) else null
	_cloud = Puffs.cloud()
	visible = true
	_hud.open(_plan)
	GameSound.play("march")
	return true

## The phone's back button: to the end of the fight, then home.
func step_back() -> void:
	if _over:
		_home.pressed.emit()
	else:
		_seconds = maxf(_seconds, float(_plan.get("end_at", 0.0)))

func is_open() -> bool:
	return visible

func is_over() -> bool:
	return _over

func close() -> void:
	visible = false
	_plan = {}
	_field = null

## The words under the result: what it cost, plainly.
static func words(plan: Dictionary) -> String:
	var lang := Fmt.lang()
	var out := PackedStringArray([Loc.t("battle.won" if plan["win"] else "battle.lost")])
	if int(plan["lost"]) > 0:
		out.append(Loc.t("battle.fallen", {"count": Fmt.amount(lang, plan["lost"])}))
	if int(plan["wounded"]) > 0:
		out.append(Loc.t("battle.wounded", {"count": Fmt.amount(lang, plan["wounded"])}))
	if int(plan["lost"]) == 0 and int(plan["wounded"]) == 0:
		out.append(Loc.t("battle.unhurt"))
	return "\n".join(out)

func _finish() -> void:
	_over = true
	_hud.end()
	_title.text = ReportsScreen.result_word("victory" if _plan["win"] else "defeat", String(_plan["sweep"]))
	_title.add_theme_color_override("font_color", HudTheme.GOLD if _plan["win"] else HudTheme.LACKING)
	_words.text = words(_plan)
	_home.text = Loc.t("battle.home")
	_more.text = Loc.t("battle.report")
	# The first fight has no report to open.
	_more.visible = _id != ""
	_card.visible = true
	_card.modulate.a = 0.0
	create_tween().tween_property(_card, "modulate:a", 1.0, 0.35)
	GameSound.play("victory" if _plan["win"] else "defeat")

func _process(delta: float) -> void:
	if not visible or _plan.is_empty():
		return
	var end_at := float(_plan["end_at"])
	_seconds += delta * (SLOW if _seconds > end_at - SLOW_FROM and _seconds < end_at else 1.0)
	if not _charged and _seconds > BattleModel.COME_S * 0.72:
		_charged = true
		_hud.shout(Loc.t("fight.charge"))
		GameSound.play("charge")
		GameSound.play("shots", -4.0)
	while _blown < (_plan["blasts"] as Array).size() and _seconds >= float(_plan["blasts"][_blown]["at"]):
		var b: Dictionary = _plan["blasts"][_blown]
		_blown += 1
		GameSound.play("blast", 0.0 if b["gate"] else -7.0)
		if b["gate"]:
			_hud.shout(Loc.t("fight.gate"))
	if not _over and _seconds >= end_at + 1.7:
		_finish()
	_hud.set_numbers(BattleModel.standing(_plan, "ours", _seconds), int(_plan["sent"]), BattleModel.standing(_plan, "theirs", _seconds), int(_plan["faced"]), delta)
	_picture.queue_redraw()
	_lights.queue_redraw()

## The view: it covers the screen, closes in as the sides meet, shakes with the ground, and rises to the flag of whoever won.
func _view() -> Transform2D:
	var size_ := _picture.size
	var cover := maxf(size_.x / _world.x, size_.y / _world.y)
	var t := _seconds
	var end_at := float(_plan["end_at"])
	var near := lerpf(0.94, 1.0, smoothstep(0.0, BattleModel.COME_S, t)) + 0.05 * smoothstep(end_at - 0.6, end_at, t) - 0.05 * smoothstep(end_at, end_at + 1.2, t)
	var fit := maxf(cover, cover * float(_place["zoom"]) * near)
	var look: Vector2 = _place["look"]
	look.x += 26.0 * sin(t * 0.55)
	if _plan["win"]:
		look = look.lerp(Vector2(lerpf(384.0, (_place["flag"] as Vector2).x, 0.4), (_place["flag"] as Vector2).y + 190.0), smoothstep(end_at + 0.2, end_at + 1.7, t))
	var jolt := BattleModel.shake(_plan, t) * 17.0
	var offset := (size_ * Vector2(0.5, LOOK_Y) - look * fit).clamp(size_ - _world * fit, Vector2.ZERO)
	return Transform2D(0.0, Vector2.ONE * fit, 0.0, offset + Vector2(sin(t * 61.0), cos(t * 47.0)) * jolt)

func _light() -> Color:
	# A night attack is fought in the dark, by the light of the shots.
	return NIGHT if _plan.get("tactic", "") == "night" else _place.get("tint", Color.WHITE)

func _draw_fight() -> void:
	if _plan.is_empty():
		return
	var view := _view()
	# A jolt must not show the edge of the picture.
	_picture.draw_rect(Rect2(Vector2.ZERO, _picture.size), Color("2a1c12"))
	_picture.draw_set_transform_matrix(view)
	var light := _light()
	if _field != null:
		_picture.draw_texture_rect(_field, Rect2(Vector2.ZERO, _world).grow(12.0), false, light)
	else:
		_picture.draw_rect(Rect2(Vector2.ZERO, _world), DUST)
	var t := _seconds
	for b: Dictionary in _plan["blasts"]:
		_scorch(b, t)
	_draw_flag(t)
	var list := []
	for f: Dictionary in _plan["fighters"]:
		var p := BattleModel.pose(_plan, f, t)
		p["kind"] = f["kind"]
		p["size"] = f["size"]
		p["lead"] = f["lead"]
		list.append(p)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"].y < b["at"].y)
	for p: Dictionary in list:
		_draw_figure(p)
		# Running feet lift the dust.
		if p["clip"] == "walk":
			_draw_puff((p["at"] as Vector2) + Vector2(-12 if p["dir"] == 0 else 12, -4), 40.0, 0.24 * float(p["alpha"]))
	for flash: Dictionary in _plan["flashes"]:
		var since := t - float(flash["at"])
		if since < 0.0 or since > PUFF_S:
			continue
		var grow := since / PUFF_S
		if since < 0.14:
			_star(flash["pos"], 21.0, float(flash["at"]) * 9.0, 1.0 - since / 0.14)
		_draw_puff((flash["pos"] as Vector2) - Vector2(0, 26.0 * grow), 34.0 + 70.0 * grow, 0.5 * (1.0 - grow))
	for s: Dictionary in _plan["throws"]:
		_draw_throw(s, t)
	for b: Dictionary in _plan["blasts"]:
		_draw_blast(b, t)
	_draw_air(t)
	_picture.draw_set_transform_matrix(Transform2D.IDENTITY)
	_shade()

## Dark corners, so the eye stays on the fight.
func _shade() -> void:
	var s := _picture.size
	var dark := Color(0.05, 0.02, 0.01, 0.42)
	var none := Color(dark, 0.0)
	var w := s.x * 0.2
	_picture.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, s.y), Vector2(0, s.y)]), PackedColorArray([dark, none, none, dark]))
	_picture.draw_polygon(PackedVector2Array([Vector2(s.x - w, 0), Vector2(s.x, 0), s, Vector2(s.x - w, s.y)]), PackedColorArray([none, dark, dark, none]))
	_picture.draw_polygon(PackedVector2Array([Vector2(0, s.y * 0.8), Vector2(s.x, s.y * 0.8), s, Vector2(0, s.y)]), PackedColorArray([none, none, dark, dark]))

func _draw_puff(at: Vector2, size_: float, alpha: float, color := DUST.lightened(0.25)) -> void:
	_picture.draw_texture_rect(_puff, Rect2(at - Vector2(size_, size_) * 0.5, Vector2(size_, size_)), false, Color(color * _light(), alpha))

func _draw_cloud(at: Vector2, size_: float, color: Color) -> void:
	_picture.draw_texture_rect(_cloud, Rect2(at - Vector2(size_, size_) * 0.5, Vector2(size_, size_)), false, color)

## A shot or a blow: a ragged star, hot in the middle.
func _star(at: Vector2, r: float, turn: float, fade: float) -> void:
	for part: Array in [[1.0, Color("e8862c")], [0.7, Color(1.0, 0.86, 0.45)], [0.4, Color(1.0, 1.0, 0.93)]]:
		var star := PackedVector2Array()
		for i in 14:
			star.append(at + Vector2.from_angle(turn + TAU * i / 14.0) * r * float(part[0]) * (1.0 + 0.3 * sin(i * 2.7 + turn) if i % 2 == 0 else 0.44))
		_picture.draw_colored_polygon(star, Color(part[1], fade))

func _draw_throw(s: Dictionary, t: float) -> void:
	var since := t - float(s["at"])
	if since < 0.0 or since > BattleModel.FLIGHT_S + 0.9:
		return
	var f := since / BattleModel.FLIGHT_S
	if f <= 1.0:
		for i in 5:
			var g := f - i * 0.035
			if g <= 0.0:
				continue
			var p := flight(s, g)
			if s["fire"]:
				_picture.draw_circle(p, 8.5 - i * 1.3, Color(FIRE.lerp(Color(0.6, 0.2, 0.1), i / 5.0), 0.9 - 0.16 * i))
			elif i == 0:
				_picture.draw_circle(p, 6.5, Color("4b4036"))
				_picture.draw_circle(p - Vector2(1.5, 2.0), 3.4, Color("8a7a68"))
		return
	var after := (since - BattleModel.FLIGHT_S) / 0.9
	var to: Vector2 = s["to"]
	if after < 0.16:
		_star(to - Vector2(0, 8), 24.0 if s["fire"] else 15.0, float(s["at"]) * 5.0, 1.0 - after / 0.16)
	for i in 4:
		var way := Vector2(i - 1.5, -0.6 - 0.3 * (i % 2))
		_draw_puff(to + way * 34.0 * after, 26.0 + 44.0 * after, 0.6 * (1.0 - after))
	if s["fire"]:
		_draw_cloud(to - Vector2(0, 40.0 * after), 34.0 + 50.0 * after, Color(0.25, 0.2, 0.18, 0.55 * (1.0 - after)))

## Where a thrown thing is, 0 to 1 along its way.
static func flight(s: Dictionary, f: float) -> Vector2:
	var from: Vector2 = s["from"]
	var to: Vector2 = s["to"]
	return from.lerp(to, f) - Vector2(0.0, 4.0 * f * (1.0 - f) * clampf(from.distance_to(to) * 0.34, 60.0, 150.0))

## The black mark a blast leaves, and the hole where a gate was.
func _scorch(b: Dictionary, t: float) -> void:
	var since := t - float(b["at"])
	if since < 0.0:
		return
	var at: Vector2 = b["pos"]
	var k := 2.0 if b["gate"] else 1.0
	_picture.draw_texture_rect(_puff, Rect2(at - Vector2(74, 34) * k, Vector2(148, 68) * k), false, Color(0.10, 0.06, 0.04, 0.75 * minf(1.0, since * 6.0)))
	if b["gate"]:
		var dark := Color(0.07, 0.04, 0.03, minf(1.0, since * 8.0))
		var hole := PackedVector2Array()
		for p: Array in [[-52, 6], [-56, -34], [-44, -78], [-22, -104], [0, -112], [26, -102], [46, -76], [54, -36], [50, 8], [20, 14], [-16, 12]]:
			hole.append(at + Vector2(p[0], p[1]) * float(_place.get("hole", 1.0)))
		_picture.draw_colored_polygon(hole, dark)
		for i in 9:
			var h := GroundMath.hash01(i, 3, 81)
			var q := at + Vector2((GroundMath.hash01(i, 1, 82) - 0.5) * 170.0, 10.0 + h * 26.0)
			_picture.draw_colored_polygon(PackedVector2Array([q + Vector2(-9 - 6 * h, 4), q + Vector2(-4, -8 - 5 * h), q + Vector2(8, -6), q + Vector2(12, 5)]), Color(Color("5a4636") * _light(), dark.a))

func _draw_blast(b: Dictionary, t: float) -> void:
	var since := t - float(b["at"])
	if since < 0.0 or since > 3.2:
		return
	var at: Vector2 = b["pos"]
	var k := 1.7 if b["gate"] else 1.0
	if since < 0.26:
		_star(at - Vector2(0, 26 * k), 92.0 * k * (0.5 + since * 3.0), float(b["at"]) * 3.0, 1.0 - since / 0.26)
	# Fire inside, smoke round it and up, earth flying out.
	for i in 11:
		var h := GroundMath.hash01(i, 7, 83)
		var a := TAU * i / 11.0
		var out := Vector2(cos(a) * 1.1, sin(a) * 0.5 - 0.5) * (30.0 + 74.0 * (1.0 - exp(-since * 4.0))) * k * (0.6 + 0.5 * h)
		var life := clampf(1.0 - since / (1.7 + 1.4 * h), 0.0, 1.0)
		var hot := clampf(1.0 - since * 2.6, 0.0, 1.0)
		var smoke := Color(0.30, 0.25, 0.22).lerp(FIRE, hot)
		_draw_cloud(at + out - Vector2(0, 62.0 * since * (0.5 + h)), (52.0 + 74.0 * minf(1.0, since * 1.6)) * k, Color(smoke, 0.85 * life))
	if since < 1.1:
		for i in 15:
			var h := GroundMath.hash01(i, 9, 84)
			var v := Vector2((GroundMath.hash01(i, 8, 85) - 0.5) * 420.0, -250.0 - 230.0 * h) * k * 0.8
			var p := at + v * since + Vector2(0, 620.0 * since * since)
			_picture.draw_circle(p, (3.0 + 4.0 * h) * k * 0.8, Color(Color("4a3a2c") * _light(), 1.0 - since / 1.1))

## The flag of whoever holds the ground goes up its pole.
func _draw_flag(t: float) -> void:
	var up := smoothstep(float(_plan["end_at"]) + 0.35, float(_plan["end_at"]) + 1.5, t)
	if up <= 0.0 or not _plan["win"]:
		return
	# It sets the canvas's transform for itself: given where it stands on the screen, then the view is put back.
	var view := _view()
	FlagCloth.draw(_picture, view * (_place["flag"] as Vector2), 1.15 * view.get_scale().x, t * 1000.0, 1.0 - up)
	_picture.draw_set_transform_matrix(view)

func _draw_air(t: float) -> void:
	var air := String(_place["air"])
	for i in 26:
		var h := GroundMath.hash01(i, 1, 91)
		var g := GroundMath.hash01(i, 2, 92)
		match air:
			"embers":
				var f := fposmod(t * (0.10 + 0.10 * h) + g, 1.0)
				var p := Vector2(_world.x * h + sin(t + i) * 26.0, _world.y * (0.95 - 0.95 * f))
				_picture.draw_circle(p, 1.8 + 2.2 * g, Color(1.0, 0.55 + 0.2 * g, 0.2, 0.9 * sin(PI * f)))
			"leaves":
				if i < 15:
					var f := fposmod(t * (0.09 + 0.06 * h) + g, 1.0)
					var p := Vector2(fposmod(_world.x * h + 90.0 * f + 30.0 * sin(t * 1.6 + i), _world.x), _world.y * f)
					var turn := t * 2.0 + i
					var d := Vector2.from_angle(turn) * 7.0
					var e := Vector2(-d.y, d.x) * (0.45 * absf(sin(turn * 1.3)) + 0.12)
					_picture.draw_colored_polygon(PackedVector2Array([p - d, p + e, p + d, p - e]), Color(Color("8fae4a").lerp(Color("c98a3a"), g), 0.9))
			"sand":
				var f := fposmod(t * (0.5 + 0.35 * h) + g, 1.0)
				var p := Vector2(_world.x * (1.2 * f - 0.1), _world.y * (0.2 + 0.75 * h) + 14.0 * sin(t * 2.0 + i))
				_picture.draw_line(p, p + Vector2(46.0 + 40.0 * g, 5.0), Color(1.0, 0.92, 0.74, 0.34 * sin(PI * f)), 2.4)
			_:
				if i < 8:
					var f := fposmod(t * 0.05 * (1.0 + h) + g, 1.0)
					_draw_puff(Vector2(_world.x * (1.3 * f - 0.15), _world.y * (0.45 + 0.4 * h)), 200.0 + 120.0 * g, 0.11 * sin(PI * f))

## The light that fire and shots throw.
func _draw_lights() -> void:
	if _plan.is_empty():
		return
	_lights.draw_set_transform_matrix(_view())
	var t := _seconds
	var dark := 1.0 if _plan.get("tactic", "") == "night" else (0.6 if _plan["place"] == "fortress" else 0.28)
	var glow := func(at: Vector2, r: float, color: Color, strength: float) -> void:
		_lights.draw_texture_rect(_puff, Rect2(at - Vector2(r, r * 0.8), Vector2(r * 2.0, r * 1.6)), false, Color(color, strength))
	for flash: Dictionary in _plan["flashes"]:
		var since := t - float(flash["at"])
		if since >= 0.0 and since < 0.2:
			glow.call(flash["pos"], 130.0, FIRE, 0.75 * dark * (1.0 - since / 0.2))
	for s: Dictionary in _plan["throws"]:
		var f := (t - float(s["at"])) / BattleModel.FLIGHT_S
		if s["fire"] and f >= 0.0 and f < 1.5:
			glow.call(flight(s, minf(f, 1.0)), 90.0, FIRE, 0.8 * dark * (1.0 if f < 1.0 else (1.5 - f) * 2.0))
	for b: Dictionary in _plan["blasts"]:
		var since := t - float(b["at"])
		if since >= 0.0 and since < 1.0:
			glow.call(b["pos"], 420.0 if b["gate"] else 260.0, FIRE, (0.35 + 0.65 * dark) * pow(1.0 - since, 2.0))
	if _plan["place"] == "fortress":
		glow.call(Vector2(384, 120), 520.0, Color(1.0, 0.25, 0.1), 0.24 + 0.05 * sin(t * 3.0))
	if _plan.get("tactic", "") == "night":
		# Torches at both edges of the field.
		for x: float in [110.0, 658.0]:
			glow.call(Vector2(x, (_place["y"] as Vector2).x), 190.0, FIRE, 0.42 + 0.05 * sin(t * 9.0 + x))

func _draw_figure(p: Dictionary) -> void:
	var kind: String = p["kind"]
	if not FigureLibrary.has(kind) or float(p["alpha"]) <= 0.0:
		return
	var clip := FigureLibrary.clip(kind, p["clip"])
	var frame := floori(float(p["seconds"]) * (RUN_FPS if p["clip"] == "walk" else float(clip["fps"])))
	if p["clip"] in ["fall", "throw"]:
		frame = mini(frame, int(clip["frames"]) - 1)
	var at: Vector2 = p["at"]
	var scale_ := FIGURE_SCALE * float(p["size"])
	var shade := FigureLibrary.shadow_of(kind) * 1.6
	_picture.draw_texture_rect(_puff, Rect2(at - Vector2(shade, shade * 0.5) * 0.5, Vector2(shade, shade * 0.5)), false, CampLife.GROUND_SHADOW * Color(1, 1, 1, p["alpha"]))
	if p["lead"]:
		# Who leads has a ring of their side's colour at their feet.
		var side := BattleHud.OURS if kind == "champion" or kind == "fighter" else BattleHud.THEIRS
		var view := _view()
		_picture.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(1.0, 0.45), 0.0, at))
		_picture.draw_arc(Vector2.ZERO, 42.0, 0.0, TAU, 32, Color(side, 0.85 * float(p["alpha"])), 5.0, true)
		_picture.draw_set_transform_matrix(view)
	_picture.draw_texture_rect_region(FigureLibrary.texture(kind, p["clip"]), FigureLibrary.rect(kind, p["clip"], at, scale_), FigureLibrary.region(kind, p["clip"], p["dir"], frame), _light() * Color(1, 1, 1, p["alpha"]))
