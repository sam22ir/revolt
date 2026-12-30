extends GutTest
## The menu on somebody else's chat message: report it or hide its writer.

func test_a_message_is_reported_or_its_writer_hidden() -> void:
	var menu: ChatMenu = add_child_autofree(ChatMenu.new())
	var got: Array = []
	menu.report_requested.connect(func(id: int) -> void: got.append(id))
	menu.block_requested.connect(func(handle: String) -> void: got.append(handle))
	var press := func(key: String) -> void:
		menu.open({"id": 7.0, "handle": "OMAR", "text": "hello", "rank": "member", "at": 0})
		menu.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == Loc.t(key))[0].pressed.emit()
		assert_false(menu.visible)
	press.call("chat.report")
	press.call("chat.block")
	press.call("chat.menuClose")
	assert_eq(got, [7, "OMAR"])

func test_only_others_messages_answer_a_tap() -> void:
	assert_eq((autofree(ChatBubble.new("m", "t", true)) as ChatBubble).mouse_filter, Control.MOUSE_FILTER_IGNORE)
	var bubble: ChatBubble = add_child_autofree(ChatBubble.new("m", "t", false))
	watch_signals(bubble)
	var at := func(down: bool, y: float) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.global_position = Vector2(0, y)
		bubble._gui_input(e)
	at.call(true, 0.0)
	at.call(false, 60.0)
	assert_signal_not_emitted(bubble, "pressed", "a scroll is no tap")
	at.call(true, 0.0)
	at.call(false, 2.0)
	assert_signal_emitted(bubble, "pressed")

func test_the_server_says_who_is_hidden() -> void:
	var api: Api = autofree(Api.new())
	var session := Session.new(api, Clock.new())
	session._take_blocked({"blocked": ["OMAR", 3]})
	assert_eq(session.blocked, ["OMAR"] as Array[String])
	session._take_blocked({})
	assert_eq(session.blocked, ["OMAR"] as Array[String], "an answer that does not say changes nothing")
	assert_true(AllianceMessages.ERROR_REASONS.has("muted"))
