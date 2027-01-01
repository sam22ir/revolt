extends GutTest
## Signing in on the first screen over a network that drops requests.

class FakeApi:
	extends RefCounted
	var replies: Array = []
	var asked := 0
	var land := ""
	func ensure_session(new_land := "") -> Dictionary:
		asked += 1
		land = new_land
		return replies.pop_front() if not replies.is_empty() else {"ok": true, "status": 200, "data": {}}

class FakeSession:
	extends RefCounted
	var replies: Array = []
	var linked := 0
	func apply(_data: Dictionary) -> void:
		pass
	func link_google(_token: String) -> Dictionary:
		linked += 1
		return replies.pop_front()

const LOST := {"ok": false, "status": 0, "data": null}
const YES := {"ok": true, "switched": true}
const NO_ANSWER := {"ok": false, "reason": "unreachable"}
const INVALID := {"ok": false, "reason": "invalid"}

var _api: FakeApi
var _session: FakeSession
var _waits: Array

func before_each() -> void:
	_api = FakeApi.new()
	_session = FakeSession.new()
	_waits = []

func _run() -> Dictionary:
	return await SignInFlow.new(_api, _session, func(n: int) -> void: _waits.append(n)).run("token")

func test_a_good_network_needs_one_try() -> void:
	_session.replies = [YES]
	assert_eq(await _run(), YES)
	assert_eq(_waits, [])

func test_the_chosen_land_goes_with_the_new_account() -> void:
	_session.replies = [YES]
	await SignInFlow.new(_api, _session, func(_n: int) -> void: pass).run("token", "island")
	assert_eq(_api.land, "island")

func test_lost_requests_are_asked_again() -> void:
	_api.replies = [LOST, LOST]
	_session.replies = [NO_ANSWER, YES]
	assert_eq(await _run(), YES)
	assert_eq(_waits, [0, 1, 2])

func test_a_dead_network_gives_the_buttons_back() -> void:
	for i: int in 10:
		_api.replies.append(LOST)
	assert_eq(await _run(), NO_ANSWER)
	assert_eq(_api.asked, SignInFlow.TRIES)
	assert_eq(_session.linked, 0)

func test_a_refused_token_is_not_asked_again() -> void:
	_session.replies = [INVALID]
	assert_eq(await _run(), INVALID)
	assert_eq(_session.linked, 1)

func test_a_lost_yes_is_settled_with_a_fresh_session() -> void:
	_session.replies = [NO_ANSWER, INVALID, YES]
	assert_eq(await _run(), YES)
