class_name MarchToken
extends Control
## One march of the player as a small round token at the map's side: the face of who leads it (or what it brings in), what it goes for on a
## badge, a ring that fills along the way and the time left under it. The ring's colour says how it goes. The whole token takes the tap.

signal pressed(id: String)

## Mockup px.
const DISC := 44.0
const WIDTH := 56.0
const HEIGHT := 60.0
const RING := 4.2
const TONES := {"gathering": Color("d9b36a"), "outbound": Color("f0c060"), "fighting": Color("e2553a"), "at_site": Color("6fb4e0"),
	"victory": Color("9cc24a"), "defeat": Color("c9684f"), "returning": Color("d9c39a")}

var id := ""
var chosen := false:
	set(v):
		if v != chosen:
			chosen = v
			queue_redraw()
var _face := Picture.new()
var _icon := HudIcon.new("marches", 32.0)
var _badge := HudIcon.new("npc_patrol", 19.0)
var _time := UiKit.label("", 10.5, HudTheme.BUTTON_TEXT, true)
var _tap := Button.new()
var _tone := Color.WHITE
var _share := 0.0
var _beat: Tween
var _key := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Its parts are laid out from its middle; only the ring's turn follows the language.
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	size = Vector2(WIDTH, HEIGHT) * HudTheme.SCALE
	custom_minimum_size = size
	var inside := HudTheme.px(DISC - RING * 2.0 - 1.0)
	_face.size = Vector2.ONE * inside
	_face.focus = Vector2(0.5, 0.18)
	_face.zoom = 1.25
	_face.radius = inside * 0.5 / HudTheme.SCALE
	_face.rim = Color(0, 0, 0, 0)
	add_child(_face)
	_icon.size = Vector2.ONE * HudTheme.px(32.0)
	add_child(_icon)
	_badge.size = Vector2.ONE * HudTheme.px(19.0)
	add_child(_badge)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time.add_theme_stylebox_override("normal", HudTheme.tag(HudTheme.px(5), HudTheme.px(0.5)))
	add_child(_time)
	_tap.focus_mode = Control.FOCUS_NONE
	_tap.set_anchors_preset(Control.PRESET_FULL_RECT)
	for look in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		_tap.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	_tap.pressed.connect(func() -> void: pressed.emit(id))
	add_child(_tap)

## Placed once it is in the tree: before that its parts do not know which way the language reads, and Arabic would mirror them away.
func _ready() -> void:
	var middle := _middle()
	_face.position = middle - _face.size * 0.5
	_icon.position = middle - _icon.size * 0.5
	_badge.position = middle + Vector2(HudTheme.px(8.0), HudTheme.px(2.0))

func _middle() -> Vector2:
	return Vector2(size.x * 0.5, HudTheme.px(DISC * 0.5 + 1.0))

## `r` is a row of MarchesModel.rows, `share` how far along its leg it is.
func show_march(r: Dictionary, share: float) -> void:
	id = String(r["id"])
	var heroes: Array = r["heroes"]
	var key := "%s|%s|%s|%s|%s" % [r["kind"], heroes, r["harvest"], r.has("friend"), "%s|%s|%s" % [r.has("work"), r.has("tents"), r.get("need", "")]]
	if key != _key:
		_key = key
		var face := Picture.texture_of("heroes/" + String(heroes[0])) if not heroes.is_empty() else null
		_face.texture = face
		_face.visible = face != null
		_face.queue_redraw()
		_icon.visible = face == null
		_icon.set_icon(icon_of(r))
		_badge.visible = face != null
		_badge.set_icon(icon_of(r))
	var tone: Color = TONES[tone_of(r)]
	if tone != _tone or absf(share - _share) > 0.003:
		_tone = tone
		_share = share
		queue_redraw()
	var text := Fmt.duration(float(r["ms"])) if String(r["time_key"]) != "" else ("…" if r.has("work") else Fmt.amount(Fmt.lang(), int(r["fighters"])) if r.has("tents") else Loc.t("march.phase.fighting"))
	if text != _time.text:
		_time.text = text
		_time.reset_size()
		_time.position = Vector2((size.x - _time.size.x) * 0.5, HudTheme.px(DISC - 3.0))
	_pulse(String(r["stage"]) == "fighting")

static func icon_of(r: Dictionary) -> String:
	if r["harvest"]:
		return SitesModel.kind_resource(String(r["kind"]))
	if r.has("work"):
		return "hammer"
	if r.has("tents"):
		return "base"
	if r.has("village"):
		return String(VillageModel.NEED_ICONS.get(r["need"], "lend_hand"))
	if r.has("friend"):
		return "lend_hand"
	if r.has("capital"):
		return "npc_fortified_line"
	return "npc_" + String(r["kind"]) if r["kind"] != "" else "marches"

static func tone_of(r: Dictionary) -> String:
	if String(r["stage"]) == "returning" and TONES.has(String(r["result"])):
		return String(r["result"])
	return String(r["stage"])

## A fight beats until its news comes.
func _pulse(on: bool) -> void:
	if on == (_beat != null) or not is_inside_tree():
		return
	if on:
		pivot_offset = _middle()
		_beat = create_tween().set_loops()
		_beat.tween_property(self, "scale", Vector2.ONE * 1.07, 0.35).set_trans(Tween.TRANS_SINE)
		_beat.tween_property(self, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_SINE)
	else:
		_beat.kill()
		_beat = null
		scale = Vector2.ONE

func _draw() -> void:
	var at := _middle()
	var r := HudTheme.px(DISC * 0.5)
	draw_circle(at + Vector2(0.0, HudTheme.px(1.6)), r + HudTheme.px(1.0), Color(0, 0, 0, 0.35), true, -1.0, true)
	draw_circle(at, r + HudTheme.px(0.9), HudTheme.RING if chosen else HudTheme.BUTTON_INK, true, -1.0, true)
	draw_circle(at, r, Color("3a281a"), true, -1.0, true)
	var line := HudTheme.px(RING - 1.0)
	var mid := r - HudTheme.px(RING * 0.5)
	draw_arc(at, mid, 0.0, TAU, 56, Color(0.09, 0.055, 0.03), line, true)
	# From the top, the way the language reads.
	var turn := TAU * clampf(_share, 0.0, 1.0) * (-1.0 if TranslationServer.get_locale().begins_with("ar") else 1.0)
	if absf(turn) > 0.02:
		draw_arc(at, mid, -PI * 0.5, -PI * 0.5 + turn, 56, _tone, line, true)

func button() -> Button:
	return _tap

func time_text() -> String:
	return _time.text
