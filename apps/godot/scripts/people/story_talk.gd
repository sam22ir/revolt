class_name StoryTalk
extends RefCounted
## How the story reaches the player: Kaddour has news when a chapter has not been told on this device yet, and calls them back when its work is
## done. Pure, over StoryModel; the words are the chapter's own scenes (still awaiting the historian, GDD section 6).

## "" (nothing to say), "news" (the current chapter was never told) or "ready" (its reward waits). `told` is how many chapters were told here.
static func state_of(state: Dictionary, background: String, told: int) -> String:
	if state.is_empty():
		return ""
	match StoryModel.status(state, background):
		"ready":
			return "ready"
		"in_progress":
			return "news" if told <= StoryModel.claimed(state) else ""
	return ""

## The pages TalkCard shows for the current chapter: his greeting, its scenes, then what is to be done.
static func pages(state: Dictionary, background: String) -> Array:
	var chapter := StoryModel.current(state, background)
	if chapter.is_empty():
		return []
	if StoryModel.status(state, background) == "ready":
		return [{"who": "kaddour", "text": Loc.t("people.kaddour.say.ready"), "voice": "ready", "button": Loc.t("story.claim")}]
	var out := [{"who": "kaddour", "text": Loc.t("people.kaddour.say.story"), "voice": "story"}]
	for i in maxi(1, int(chapter.get("scenes", 1))):
		out.append({"who": "kaddour", "text": Loc.t(StoryModel.scene_key(background, chapter, i + 1)), "title": Loc.t(StoryModel.title_key(background, chapter)), "picture": StoryModel.picture(background, chapter)})
	var todo := PackedStringArray([Loc.t("people.todo")])
	for o: Variant in chapter.get("objectives", []):
		if o is Dictionary:
			todo.append("• " + StoryScreen.objective_sentence(o))
	out.append({"who": "kaddour", "text": "\n".join(todo), "button": Loc.t("people.onIt")})
	return out
