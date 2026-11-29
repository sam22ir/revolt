extends GutTest
## Session against a fake Api: replies sync the clock and replace the base, refreshes coalesce, a refused intent still
## carries the base, a 401 is reported and nothing more, and the alliance feed state follows the socket frames.

class FakeApi:
	extends RefCounted
	var token := "t"
	var calls: Array[String] = []
	var replies: Array = []
	var posted: Array = []

	func save_token(new_token: String) -> void:
		token = new_token
	func forget_token() -> void:
		token = ""

	## One frame per request, so tests can overlap calls.
	func get_json(path: String) -> Dictionary:
		calls.append(path)
		await (Engine.get_main_loop() as SceneTree).process_frame
		return replies.pop_front() if not replies.is_empty() else {"ok": false, "status": 0, "data": null}
	func post_json(path: String, body: Variant = {}) -> Dictionary:
		calls.append(path)
		posted.append(body)
		await (Engine.get_main_loop() as SceneTree).process_frame
		return replies.pop_front() if not replies.is_empty() else {"ok": false, "status": 0, "data": null}

var _ticks := [0]

func after_each() -> void:
	Loc.background_id = ""

func _session(api: FakeApi) -> Session:
	var s := Session.new(api, Clock.new())
	_ticks = [0]
	s.ticks = func() -> int: return _ticks[0]
	return s

func _state(food: int, last: int = 100) -> Dictionary:
	return {"resources": {"food": food}, "levels": {"farm": 1}, "lastUpdated": last}

func _ok(data: Dictionary) -> Dictionary:
	return {"ok": true, "status": 200, "data": data}

func test_apply_syncs_the_clock_and_replaces_the_base() -> void:
	var s := _session(FakeApi.new())
	s.apply({"state": _state(500), "now": 1_000_000, "liberations": [{"region": 3}]})
	assert_true(s.clock.is_synced())
	assert_eq(s.clock.now_ms(0), 1_000_000)
	assert_eq(s.resources, {"food": 500})
	assert_eq(s.last_updated, 100)
	assert_eq(s.liberations, [{"region": 3}])

func test_a_reply_without_state_only_syncs_the_clock() -> void:
	var s := _session(FakeApi.new())
	s.apply({"state": _state(500), "now": 1_000_000})
	s.apply({"now": 1_002_000})
	assert_eq(s.resources, {"food": 500}, "the base is untouched")
	assert_eq(s.clock.now_ms(0), 1_002_000)

func test_a_late_older_reply_does_not_move_the_clock_back() -> void:
	var s := _session(FakeApi.new())
	s.apply({"now": 1_004_000})
	_ticks[0] = 100
	s.apply({"now": 1_001_000})
	assert_eq(s.clock.now_ms(100), 1_004_100)

func test_refresh_fetches_state_and_applies_it() -> void:
	var api := FakeApi.new()
	api.replies = [_ok({"state": _state(700), "now": 2_000_000})]
	var s := _session(api)
	await s.refresh()
	assert_eq(api.calls, ["/v1/state"])
	assert_eq(s.resources, {"food": 700})

func test_refreshes_during_a_fetch_are_folded_into_one_more() -> void:
	var api := FakeApi.new()
	api.replies = [_ok({"state": _state(1), "now": 1}), _ok({"state": _state(2), "now": 2})]
	var s := _session(api)
	s.refresh()
	s.refresh()
	s.refresh()
	assert_eq(api.calls.size(), 1, "one request in flight, the rest wait")
	await wait_until(func() -> bool: return api.calls.size() >= 2 and s.resources == {"food": 2}, 5.0)
	await wait_process_frames(3)
	assert_eq(api.calls.size(), 2, "exactly one follow-up, so a push that landed after the answer is not lost")
	assert_eq(s.resources, {"food": 2})

func test_a_refresh_after_the_loop_ended_starts_a_new_fetch() -> void:
	var api := FakeApi.new()
	api.replies = [_ok({"state": _state(1), "now": 1}), _ok({"state": _state(2), "now": 2})]
	var s := _session(api)
	await s.refresh()
	await s.refresh()
	assert_eq(api.calls.size(), 2)

func test_a_refused_intent_still_applies_the_base() -> void:
	var api := FakeApi.new()
	api.replies = [_ok({"ok": false, "reason": "insufficient_resources", "state": _state(40), "now": 3_000_000})]
	var s := _session(api)
	var verdict := await s.send_intent({"type": "upgrade", "building": "farm"})
	assert_eq(verdict, {"ok": false, "reason": "insufficient_resources"})
	assert_eq(s.resources, {"food": 40})
	assert_eq(api.posted, [{"type": "upgrade", "building": "farm"}])

func test_an_accepted_intent_returns_ok_and_applies_the_base() -> void:
	var api := FakeApi.new()
	api.replies = [_ok({"ok": true, "state": _state(10), "now": 3_000_000})]
	var s := _session(api)
	var verdict := await s.send_intent({"type": "upgrade", "building": "farm"})
	assert_eq(verdict, {"ok": true, "reason": ""})
	assert_eq(s.resources, {"food": 10})

func test_an_intent_with_no_answer_is_unreachable() -> void:
	var s := _session(FakeApi.new())
	var verdict := await s.send_intent({"type": "upgrade", "building": "farm"})
	assert_eq(verdict, {"ok": false, "reason": "unreachable"})

func test_a_401_is_reported_and_changes_nothing() -> void:
	var api := FakeApi.new()
	api.replies = [{"ok": false, "status": 401, "data": {"error": "unauthorized"}}]
	var s := _session(api)
	s.apply({"state": _state(500), "now": 1})
	watch_signals(s)
	await s.refresh()
	assert_signal_emitted(s, "auth_lost")
	assert_eq(s.resources, {"food": 500}, "the base stays; no new guest is created here")

func test_reports_keep_the_newest_first_and_are_capped() -> void:
	var s := _session(FakeApi.new())
	watch_signals(s)
	for i in Session.MAX_REPORTS + 5:
		s.add_report(_report("r%d" % i, float(i)))
	assert_eq(s.reports.size(), Session.MAX_REPORTS)
	assert_eq(s.reports[0]["id"], "r%d" % (Session.MAX_REPORTS + 4))
	assert_signal_emit_count(s, "report_received", Session.MAX_REPORTS + 5)

func _line(id: int) -> Dictionary:
	return {"id": id, "at": 1, "handle": "H", "rank": "member", "text": "t%d" % id}

func test_chat_history_replaces_and_live_lines_append_once() -> void:
	var s := _session(FakeApi.new())
	assert_false(s.apply_alliance_message({"type": "history", "messages": [_line(1), _line(2)]}))
	assert_eq(s.chat.size(), 2)
	s.apply_alliance_message({"type": "chat", "message": _line(3)})
	s.apply_alliance_message({"type": "chat", "message": _line(3)})
	s.apply_alliance_message({"type": "chat", "message": _line(2)})
	assert_eq(s.chat.size(), 3, "a line that is already there, or older, is not added again")
	s.apply_alliance_message({"type": "history", "messages": [_line(5)]})
	assert_eq(s.chat.size(), 1, "a reconnect's history replaces the chat")

func test_chat_is_capped_to_the_newest_lines() -> void:
	var s := _session(FakeApi.new())
	var lines := []
	for i in Session.MAX_CHAT + 10:
		lines.append(_line(i + 1))
	s.apply_alliance_message({"type": "history", "messages": lines})
	assert_eq(s.chat.size(), Session.MAX_CHAT)
	assert_eq(int(s.chat[0]["id"]), 11)

func test_kicked_clears_the_chat_and_asks_the_caller_to_stop() -> void:
	var s := _session(FakeApi.new())
	s.apply_alliance_message({"type": "history", "messages": [_line(1)]})
	watch_signals(s)
	assert_true(s.apply_alliance_message({"type": "kicked"}))
	assert_eq(s.chat, [])
	assert_signal_emitted(s, "alliance_changed")

func test_member_and_help_changes_are_announced() -> void:
	var s := _session(FakeApi.new())
	watch_signals(s)
	s.apply_alliance_message({"type": "members_changed"})
	s.apply_alliance_message({"type": "help_changed"})
	assert_signal_emit_count(s, "alliance_changed", 2)

func test_a_late_older_state_reply_does_not_overwrite_a_newer_base() -> void:
	var s := _session(FakeApi.new())
	watch_signals(s)
	s.apply({"state": _state(10), "now": 2000, "liberations": [{"region": 1}]})
	# A /v1/state fetch started before the intent answers after it.
	s.apply({"state": _state(500), "now": 1000, "liberations": [{"region": 9}]})
	assert_eq(s.resources, {"food": 10}, "the older base was not applied")
	assert_eq(s.liberations, [{"region": 1}])
	assert_signal_emit_count(s, "state_changed", 1)

func test_an_equal_or_newer_reply_is_taken() -> void:
	var s := _session(FakeApi.new())
	s.apply({"state": _state(10), "now": 2000})
	s.apply({"state": _state(20), "now": 2000})
	assert_eq(s.resources, {"food": 20}, "equal is taken")
	s.apply({"state": _state(30), "now": 3000})
	assert_eq(s.resources, {"food": 30})

func test_a_reply_without_a_stamp_is_taken() -> void:
	var s := _session(FakeApi.new())
	s.apply({"state": _state(10), "now": 2000})
	s.apply({"state": _state(40)})
	assert_eq(s.resources, {"food": 40})

func test_snapshot_liberations_follow_the_same_rule() -> void:
	var s := _session(FakeApi.new())
	s.set_liberations([{"region": 1}], 2000)
	s.set_liberations([{"region": 2}], 1000)
	assert_eq(s.liberations, [{"region": 1}], "an older snapshot does not win")
	s.set_liberations([{"region": 3}], 3000)
	assert_eq(s.liberations, [{"region": 3}])

## The running upgrade: the client asks the server when it is over; it never completes it by itself.

func _job(ends_at: int) -> Dictionary:
	return {"building": "farm", "toLevel": 2, "startedAt": ends_at - 30_000, "endsAt": ends_at}

func _with_job(api: FakeApi, ends_at: int) -> Session:
	var s := _session(api)
	var st := _state(10)
	st["queue"] = _job(ends_at)
	s.apply({"state": st, "now": ends_at - 30_000})
	return s

func test_the_background_comes_from_the_account() -> void:
	var s := _session(FakeApi.new())
	s.apply({"account": {"background": "algeria"}, "state": _state(1), "now": 1})
	assert_eq(s.background, "algeria")

func test_nothing_is_asked_while_the_job_runs() -> void:
	var api := FakeApi.new()
	var s := _with_job(api, 100_000)
	_ticks[0] = 29_000
	s.tick()
	assert_eq(api.calls.size(), 0)
	_ticks[0] = 30_000 + Session.COMPLETION_MARGIN_MS - 1
	s.tick()
	assert_eq(api.calls.size(), 0, "not before the margin")

func test_the_server_is_asked_once_the_job_is_over() -> void:
	var api := FakeApi.new()
	var done := _state(10)
	done["queue"] = null
	api.replies = [_ok({"state": done, "now": 100_500})]
	var s := _with_job(api, 100_000)
	_ticks[0] = 30_000 + Session.COMPLETION_MARGIN_MS
	s.tick()
	await wait_until(func() -> bool: return s.queue() == null, 5.0)
	assert_eq(api.calls, ["/v1/state"])
	s.tick()
	s.tick()
	assert_eq(api.calls.size(), 1, "an answer with no job ends the watch")

func test_a_still_running_answer_is_asked_again_later_and_the_asking_is_bounded() -> void:
	var api := FakeApi.new()
	var running := _state(10)
	running["queue"] = _job(100_000)
	for i in 10:
		api.replies.append(_ok({"state": running, "now": 99_990}))
	var s := _with_job(api, 100_000)
	var ticks_at := 30_000 + Session.COMPLETION_MARGIN_MS
	_ticks[0] = ticks_at
	s.tick()
	await wait_process_frames(3)
	assert_eq(api.calls.size(), 1)
	_ticks[0] = ticks_at + Session.COMPLETION_RETRY_MS - 1
	s.tick()
	assert_eq(api.calls.size(), 1, "waits out the retry delay")
	for i in 12:
		_ticks[0] += Session.COMPLETION_RETRY_MS
		s.tick()
		await wait_process_frames(3)
	assert_eq(api.calls.size(), Session.MAX_COMPLETION_ASKS, "it stops asking for this job")

func test_a_new_job_gets_its_own_asks() -> void:
	var api := FakeApi.new()
	var s := _with_job(api, 100_000)
	_ticks[0] = 30_000 + Session.COMPLETION_MARGIN_MS
	s.tick()
	await wait_process_frames(3)
	var next := _state(10)
	next["queue"] = _job(500_000)
	s.apply({"state": next, "now": 470_000})
	_ticks[0] += 1_000  # a second after that sync, the new job (ends at 500_000) has a long way to go
	s.tick()
	assert_eq(api.calls.size(), 1, "the new job is not over yet, so nothing more is asked")

func test_the_background_becomes_the_active_one_for_every_text() -> void:
	var s := _session(FakeApi.new())
	s.apply({"account": {"background": "vietnam"}, "state": _state(1), "now": 1})
	assert_eq(Loc.background_id, "vietnam")

## Online and offline: the Phaser store's rule (a failed state or intent request goes offline, an answer comes back).

func test_a_failed_request_goes_offline_and_an_answer_comes_back() -> void:
	var api := FakeApi.new()
	api.replies = [{"ok": false, "status": 0, "data": null}, _ok({"state": _state(5), "now": 9})]
	var s := _session(api)
	watch_signals(s)
	assert_true(s.online)
	await s.refresh()
	assert_false(s.online)
	assert_signal_emitted_with_parameters(s, "connection_changed", [false])
	await s.refresh()
	assert_true(s.online)
	assert_signal_emit_count(s, "connection_changed", 2)

func test_rate_limits_and_server_errors_are_offline_but_a_401_and_a_400_are_not() -> void:
	for status in [429, 500, 503]:
		var api := FakeApi.new()
		api.replies = [{"ok": false, "status": status, "data": null}]
		var s := _session(api)
		await s.refresh()
		assert_false(s.online, "status %d" % status)
	for status in [401, 400]:
		var api := FakeApi.new()
		api.replies = [{"ok": false, "status": status, "data": {"error": "x"}}]
		var s := _session(api)
		await s.refresh()
		assert_true(s.online, "status %d does not say the server is unreachable" % status)

func test_a_socket_frame_proves_the_server_is_reachable() -> void:
	var api := FakeApi.new()
	var s := _session(api)
	await s.refresh()
	assert_false(s.online)
	watch_signals(s)
	s.mark_reachable()
	assert_true(s.online)
	assert_signal_emit_count(s, "connection_changed", 1)
	s.mark_reachable()
	assert_signal_emit_count(s, "connection_changed", 1, "no change, no signal")

func test_while_offline_the_base_is_asked_for_again_every_ten_seconds() -> void:
	var api := FakeApi.new()
	var s := _session(api)
	await s.refresh()
	assert_false(s.online)
	var asked := api.calls.size()
	_ticks[0] = Session.OFFLINE_RETRY_MS - 1
	s.tick()
	assert_eq(api.calls.size(), asked, "not before the delay")
	_ticks[0] = Session.OFFLINE_RETRY_MS
	s.tick()
	assert_eq(api.calls.size(), asked + 1)
	await wait_process_frames(3)
	s.tick()
	assert_eq(api.calls.size(), asked + 1, "and not again at once")

func test_an_answer_during_the_retry_brings_it_back_online() -> void:
	var api := FakeApi.new()
	var s := _session(api)
	await s.refresh()
	api.replies = [_ok({"state": _state(7), "now": 20})]
	_ticks[0] = Session.OFFLINE_RETRY_MS
	s.tick()
	await wait_until(func() -> bool: return s.online, 5.0)
	assert_eq(s.resources, {"food": 7})

func test_coming_back_online_through_a_socket_frame_fetches_the_base_once() -> void:
	var api := FakeApi.new()
	var s := _session(api)
	await s.refresh()  # no answer: offline
	assert_false(s.online)
	var asked := api.calls.size()
	api.replies = [_ok({"state": _state(9), "now": 30})]
	s.mark_reachable()
	await wait_until(func() -> bool: return s.resources == {"food": 9}, 5.0)
	assert_true(s.online)
	assert_eq(api.calls.size(), asked + 1, "exactly one /v1/state")

func test_a_socket_frame_while_online_fetches_nothing() -> void:
	var api := FakeApi.new()
	var s := _session(api)
	s.mark_reachable()
	await wait_process_frames(3)
	assert_eq(api.calls.size(), 0)

func _report(id: String, at: float) -> Dictionary:
	var none := {"infantry": 0, "scouts": 0, "heavy": 0, "porters": 0}
	return {
		"id": id, "at": at, "result": "victory", "rounds": 2,
		"target": {"kind": "patrol", "level": 1, "x": 3, "y": 4},
		"sent": {"infantry": 5, "scouts": 0, "heavy": 0, "porters": 0}, "survivors": none, "wounded": none, "lost": none,
		"defenders": none, "defendersKilled": none, "loot": {"food": 10, "materiel": 0, "funds": 0, "support": 0}, "seed": null,
	}

func test_a_pushed_report_is_announced_once_and_listed_newest_first() -> void:
	var s := _session(FakeApi.new())
	var announced: Array = []
	s.report_received.connect(func(r: Dictionary) -> void: announced.append(r["id"]))
	s.add_report(_report("b", 200))
	s.add_report(_report("a", 100))
	s.add_report(_report("b", 200))
	assert_eq(announced, ["b", "a"], "a replayed report is not announced again")
	assert_eq(s.reports.map(func(r: Dictionary) -> String: return r["id"]), ["b", "a"])

func test_the_fetched_list_merges_with_a_pushed_report_and_announces_nothing() -> void:
	var api := FakeApi.new()
	api.replies = [_ok({"reports": [_report("a", 100), _report("z", 50), "junk"], "now": 5000})]
	var s := _session(api)
	var announced: Array = []
	var changes := [0]
	s.report_received.connect(func(r: Dictionary) -> void: announced.append(r["id"]))
	s.reports_changed.connect(func() -> void: changes[0] += 1)
	s.add_report(_report("b", 200))
	await s.load_reports()
	assert_eq(s.reports.map(func(r: Dictionary) -> String: return r["id"]), ["b", "a", "z"], "the pushed report is kept, the junk dropped")
	assert_eq(announced, ["b"], "only the pushed report was announced")
	assert_eq(changes[0], 2, "the list changed once for the push and once for the fetch")
	assert_eq(s.clock.now_ms(0), 5000, "the fetch syncs the clock")

func test_a_refused_fetch_changes_nothing_and_a_401_reports_auth_lost() -> void:
	var api := FakeApi.new()
	api.replies = [{"ok": false, "status": 401, "data": null}]
	var s := _session(api)
	s.add_report(_report("a", 100))
	var lost := [false]
	s.auth_lost.connect(func() -> void: lost[0] = true)
	await s.load_reports()
	assert_true(lost[0])
	assert_eq(s.reports.size(), 1)

func _training(ends_at: int) -> Dictionary:
	return {"troop": "infantry", "count": 5, "startedAt": ends_at - 30_000, "endsAt": ends_at}

func _with_training(api: FakeApi, ends_at: int) -> Session:
	var s := _session(api)
	var st := _state(10)
	st["training"] = _training(ends_at)
	s.apply({"state": st, "now": ends_at - 30_000})
	return s

func test_a_training_batch_is_asked_once_it_is_over() -> void:
	var api := FakeApi.new()
	var done := _state(10)
	done["training"] = null
	api.replies = [_ok({"state": done, "now": 100_500})]
	var s := _with_training(api, 100_000)
	_ticks[0] = 29_000
	s.tick()
	assert_eq(api.calls.size(), 0, "nothing is asked while the batch runs")
	_ticks[0] = 30_000 + Session.COMPLETION_MARGIN_MS
	s.tick()
	await wait_until(func() -> bool: return s.state.get("training") == null, 5.0)
	assert_eq(api.calls, ["/v1/state"])
	s.tick()
	assert_eq(api.calls.size(), 1, "an answer with no batch ends the watch")

func test_a_running_batch_answer_is_asked_again_and_bounded() -> void:
	var api := FakeApi.new()
	var running := _state(10)
	running["training"] = _training(100_000)
	for i in 10:
		api.replies.append(_ok({"state": running, "now": 99_990}))
	var s := _with_training(api, 100_000)
	var at := 30_000 + Session.COMPLETION_MARGIN_MS
	_ticks[0] = at
	s.tick()
	await wait_process_frames(3)
	_ticks[0] = at + Session.COMPLETION_RETRY_MS - 1
	s.tick()
	assert_eq(api.calls.size(), 1, "waits out the retry delay")
	for i in 12:
		_ticks[0] += Session.COMPLETION_RETRY_MS
		s.tick()
		await wait_process_frames(3)
	assert_eq(api.calls.size(), Session.MAX_COMPLETION_ASKS, "it stops asking for this batch")

func test_an_upgrade_and_a_batch_each_get_their_own_asks() -> void:
	var api := FakeApi.new()
	var st := _state(10)
	st["queue"] = _job(100_000)
	st["training"] = _training(200_000)
	var upgraded := _state(10)
	upgraded["queue"] = null
	upgraded["training"] = _training(200_000)
	api.replies = [_ok({"state": upgraded, "now": 99_000}), _ok({"state": upgraded, "now": 169_000})]
	var s := _session(api)
	s.apply({"state": st, "now": 70_000})
	_ticks[0] = 30_000 + Session.COMPLETION_MARGIN_MS
	s.tick()
	await wait_until(func() -> bool: return s.queue() == null, 5.0)
	assert_eq(api.calls.size(), 1, "the upgrade is over, the batch is not")
	_ticks[0] = 170_000 + Session.COMPLETION_MARGIN_MS
	s.tick()
	await wait_process_frames(3)
	assert_eq(api.calls.size(), 2, "the batch's own watch asks when it is over")

func test_a_job_that_a_help_shortened_is_asked_about_at_its_new_end() -> void:
	var api := FakeApi.new()
	var done := _state(10)
	done["queue"] = null
	api.replies = [_ok({"state": done, "now": 90_500})]
	var s := _with_job(api, 100_000)
	# A help moved the end 10 s earlier, to 90 000; the state that says so arrives while the server clock reads 80 000.
	var shorter := _state(10)
	shorter["queue"] = _job(90_000)
	s.apply({"state": shorter, "now": 80_000})
	# 10 s of the device clock later the server clock reads 90 000: the new end, but before the old one (100 000).
	_ticks[0] = 10_000 + Session.COMPLETION_MARGIN_MS - 1
	s.tick()
	assert_eq(api.calls.size(), 0, "not before the new end plus the margin")
	_ticks[0] = 10_000 + Session.COMPLETION_MARGIN_MS
	s.tick()
	await wait_until(func() -> bool: return s.queue() == null, 5.0)
	assert_eq(api.calls, ["/v1/state"], "asked at the new end, ten seconds before the old one")

func test_the_account_comes_with_a_reply_and_a_rename_replaces_it() -> void:
	var api := FakeApi.new()
	var s := _session(api)
	watch_signals(s)
	s.apply({"now": 1000, "account": {"id": "a", "handle": "BAF466", "nameChosen": false, "nameChangeAt": 0, "background": "algeria", "google": null}})
	assert_eq(s.account["handle"], "BAF466")
	assert_signal_emit_count(s, "account_changed", 1)
	s.apply({"now": 1001, "account": s.account.duplicate()})
	assert_signal_emit_count(s, "account_changed", 1, "the same account again says nothing")
	api.replies.append({"ok": true, "status": 200, "data": {"ok": true, "now": 1002, "account": {"id": "a", "handle": "Amine", "nameChosen": true, "nameChangeAt": 9000, "background": "algeria", "google": null}}})
	var r: Dictionary = await s.rename("Amine")
	assert_eq(api.calls[-1], "/v1/account/name")
	assert_eq(api.posted[-1], {"name": "Amine"})
	assert_true(r["ok"])
	assert_eq(s.account["handle"], "Amine")
	assert_signal_emit_count(s, "account_changed", 2)
	api.replies.append({"ok": true, "status": 200, "data": {"ok": false, "reason": "too_soon", "nameChangeAt": 9000, "now": 1003}})
	r = await s.rename("Karim")
	assert_eq(r, {"ok": false, "reason": "too_soon", "nameChangeAt": 9000})
	assert_eq(s.account["handle"], "Amine")
	r = await s.rename("Karim")
	assert_eq(r["reason"], "unreachable")

func test_linking_google_keeps_the_base_and_reports_the_account() -> void:
	var api := FakeApi.new()
	api.replies = [_ok({"token": "t", "switched": false, "account": {"id": "a", "handle": "g", "google": {"email": "a@b.co"}}, "state": _state(5), "now": 100})]
	var s := _session(api)
	var r: Dictionary = await s.link_google("idtoken")
	assert_eq(api.calls, ["/v1/auth/google"])
	assert_eq(api.posted[0], {"idToken": "idtoken"})
	assert_eq(r, {"ok": true, "switched": false})
	assert_eq(s.account["google"]["email"], "a@b.co")

func test_linking_a_google_account_that_owns_a_base_switches_the_token() -> void:
	var api := FakeApi.new()
	api.replies = [_ok({"token": "new", "switched": true, "account": {"id": "b", "handle": "h"}, "state": _state(5), "now": 100})]
	var r: Dictionary = await _session(api).link_google("idtoken")
	assert_eq(r, {"ok": true, "switched": true})
	assert_eq(api.token, "new")

func test_a_refused_google_token_is_invalid_and_is_not_a_lost_session() -> void:
	var api := FakeApi.new()
	api.replies = [{"ok": false, "status": 401, "data": {"error": "invalid_google_token"}}]
	var s := _session(api)
	watch_signals(s)
	var r: Dictionary = await s.link_google("bad")
	assert_eq(r, {"ok": false, "reason": "invalid"})
	assert_signal_not_emitted(s, "auth_lost")

func test_signing_out_ends_the_session_and_forgets_the_token() -> void:
	var api := FakeApi.new()
	api.replies = [_ok({"ok": true, "now": 100})]
	var s := _session(api)
	s.account = {"handle": "g", "google": {"email": "a@b.co"}}
	var done: bool = await s.sign_out()
	assert_true(done)
	assert_eq(api.calls, ["/v1/logout"])
	assert_eq(api.token, "")

func test_a_guest_cannot_sign_out() -> void:
	var api := FakeApi.new()
	var s := _session(api)
	s.account = {"handle": "g", "google": null}
	var done: bool = await s.sign_out()
	assert_false(done)
	assert_eq(api.calls, [])
	assert_eq(api.token, "t")
