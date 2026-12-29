class_name RewardChips
extends RefCounted
## A reward's items (MissionsModel.reward_items, LiveModel.items) as chips.

static func build(items: Array) -> HFlowContainer:
	var lang := Fmt.lang()
	var chips: Array = []
	for item: Dictionary in items:
		match String(item["kind"]):
			"resource":
				chips.append(UiKit.cost_chip(String(item["id"]), Fmt.amount(lang, item["amount"]), false))
			"shards":
				chips.append(UiKit.stat_chip("heroes", Fmt.amount(lang, item["amount"])))
			"tokens":
				chips.append(UiKit.stat_chip("clock", Loc.t("reward.tokens", {"count": Fmt.amount(lang, item["amount"])})))
			"item":
				chips.append(UiKit.stat_chip(ItemModel.icon(String(item["id"])), "%s ×%s" % [ItemModel.time_text(String(item["id"])), Fmt.amount(lang, item["amount"])]))
			"pass_xp":
				chips.append(UiKit.stat_chip("power", Loc.t("missions.passXp", {"count": Fmt.amount(lang, item["amount"])})))
			"cosmetic":
				chips.append(UiKit.stat_chip("trophy", Loc.t("cosmetic." + String(item["id"]))))
	return UiKit.chips(chips)
