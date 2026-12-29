class_name BagScreen
extends PageFrame
## The Bag page of the modern era (opened from the bottom bar's last slot): what the player holds that is not a resource. Speed-up
## tokens (spent on a running job from its sheet) and hero shards (spent on the Heroes page). Fetches the wallet each time it opens.
## Back announces `closed`.

signal closed
## A speed-up in the bag was tapped.
signal item_requested(id: String)

var _session: Session
var _key := ""

func _init() -> void:
	super("bag")

func _ready() -> void:
	back_pressed.connect(func() -> void: closed.emit())
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			_key = ""
			if _session != null:
				_session.load_wallet()
			_render())
	_render()

func setup(session: Session) -> void:
	_session = session
	session.store_changed.connect(_render)
	_render()

## Draws the texts again (the language changed).
func refresh() -> void:
	_key = ""
	_render()

func _render() -> void:
	if _session == null or not is_visible_in_tree():
		return
	set_title(Loc.t("bag.title"), Loc.t("settings.back"))
	var rows := BagModel.rows(_session.wallet, _session.state)
	var key := "|".join([TranslationServer.get_locale(), JSON.stringify(rows), JSON.stringify(ItemModel.bag(_session.state)), Loc.era_id])
	if key == _key:
		return
	_key = key
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var bag := ItemModel.bag(_session.state)
	if not bag.is_empty():
		var held := UiKit.section("hourglass", Loc.t("speed.title"))
		var grid := ItemGrid.new(bag)
		grid.tapped.connect(func(id: String) -> void: item_requested.emit(id))
		UiKit.card_body(held).add_child(GiftsScreen._room(grid))
		body.add_child(held)
	if bag.is_empty() and BagModel.is_empty(rows) and not (int(rows[0]["count"]) < 0 and int(rows[1]["count"]) < 0):
		body.add_child(EmptyState.new("bag", Loc.t("bag.empty")))
		return
	var lang := Fmt.lang()
	for r in rows:
		body.add_child(_item_card(r, lang))

func _item_card(r: Dictionary, lang: String) -> Control:
	var card := UiKit.card()
	card.name = "Item_" + String(r["id"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	var icon := HudIcon.new(String(r["icon"]), 40.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(UiKit.label(Loc.t("bag.%s.name" % r["id"]), UiKit.BODY + 2.0, HudTheme.TEXT, true, true))
	text.add_child(UiKit.label(Loc.t("bag.%s.desc" % r["id"]), UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))
	row.add_child(text)
	var count := int(r["count"])
	var value := UiKit.label("…" if count < 0 else Fmt.amount(lang, count), UiKit.TITLE, HudTheme.GOLD, true)
	value.name = "Count"
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(value)
	UiKit.card_body(card).add_child(row)
	return card
