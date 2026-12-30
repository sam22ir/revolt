class_name ShopPanel
extends VBoxContainer
## The alliance's shop: the player's sparks, and a row for each offer with what is in it and its price. The server decides every purchase.

signal bought(id: String)

const SPARK := Color("ffce5c")

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", roundi(HudTheme.px(8)))

func show_alliance(alliance: Dictionary, state: Dictionary) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var lang := Fmt.lang()
	var today: Dictionary = alliance["today"] if alliance.get("today") is Dictionary else {}
	var head := UiKit.section("spark", Loc.t("together.shop.title"))
	UiKit.section_value(head, "%s: %s" % [Loc.t("together.shop.have"), Fmt.amount(lang, ShopModel.sparks(state))])
	UiKit.card_body(head).add_child(UiKit.label(Loc.t("together.shop.hint"), UiKit.SMALL + 0.5, HudTheme.TEXT_SECOND, false, true))
	add_child(head)
	var card := UiKit.card()
	var body := UiKit.card_body(card)
	for id: String in ShopModel.ids():
		if body.get_child_count() > 0:
			body.add_child(UiKit.divider())
		body.add_child(_row(ShopModel.offer(state, id, int(alliance.get("level", 1)), int(today.get("day", 0)))))
	add_child(card)

func _row(o: Dictionary) -> Control:
	var lang := Fmt.lang()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(9)))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", roundi(HudTheme.px(3)))
	words.add_child(UiKit.label(Loc.t("together.shop.offer." + String(o["id"])), UiKit.BODY + 1.0, HudTheme.BUTTON_TEXT, true, true))
	words.add_child(RewardChips.build(o["items"]))
	var line := Loc.t("together.shop.left", {"count": Fmt.amount(lang, o["left"])})
	if o["lock"] == "level":
		line = Loc.t("together.shop.level", {"level": Fmt.amount(lang, o["level"])})
	elif o["lock"] == "sold":
		line = Loc.t("together.shop.gone")
	words.add_child(UiKit.label(line, UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))
	row.add_child(words)
	var buy := Button.new()
	buy.text = Fmt.amount(lang, o["price"])
	buy.icon = HudIcon.load_texture("spark" if o["lock"] != "level" else "lock")
	buy.expand_icon = true
	buy.focus_mode = Control.FOCUS_NONE
	buy.mouse_filter = Control.MOUSE_FILTER_PASS
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.custom_minimum_size = Vector2(88.0, UiKit.TAP) * HudTheme.SCALE
	HudTheme.dress(buy, "green")
	buy.disabled = o["lock"] != ""
	buy.pressed.connect(func() -> void:
		buy.disabled = true
		bought.emit(String(o["id"])))
	row.add_child(buy)
	return row
