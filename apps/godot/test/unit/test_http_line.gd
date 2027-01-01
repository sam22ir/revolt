extends GutTest
## HttpLine: requests go over one connection that stays open, against a small server in this process.

var _server: TCPServer
var _peers: Array[StreamPeerTCP] = []
var _seen: Array[String] = []
## What the server answers each request with; "close" drops the connection instead.
var _answers: Array[String] = []

func before_each() -> void:
	_server = TCPServer.new()
	_server.listen(18099, "127.0.0.1")
	_peers.clear()
	_seen.clear()
	_answers.clear()

func after_each() -> void:
	_server.stop()

func _serve() -> void:
	if _server.is_connection_available():
		_peers.append(_server.take_connection())
	for p: StreamPeerTCP in _peers.duplicate():
		p.poll()
		if p.get_status() != StreamPeerTCP.STATUS_CONNECTED or p.get_available_bytes() <= 0:
			continue
		_seen.append(p.get_utf8_string(p.get_available_bytes()).get_slice("\r\n", 0))
		var say: String = _answers.pop_front() if not _answers.is_empty() else "{}"
		if say == "close":
			p.disconnect_from_host()
			_peers.erase(p)
			continue
		p.put_data(("HTTP/1.1 200 OK\r\ncontent-type: application/json\r\ncontent-length: %d\r\n\r\n%s" % [say.to_utf8_buffer().size(), say]).to_utf8_buffer())

func _api() -> Api:
	var api: Api = add_child_autofree(Api.new())
	api.base_url = "http://127.0.0.1:18099"
	return api

## Runs `ask` while the small server answers.
func _run(ask: Callable) -> Dictionary:
	var out := {}
	var go := func() -> void: out["reply"] = await ask.call()
	go.call()
	for i in 400:
		if out.has("reply"):
			break
		_serve()
		await wait_process_frames(1)
	return out.get("reply", {})

func test_presses_share_one_open_connection() -> void:
	var api := _api()
	_answers = ['{"n":1}', '{"n":"مرحبا"}', '{"n":3}']
	assert_eq(await _run(api.get_json.bind("/v1/state")), {"ok": true, "status": 200, "data": {"n": 1.0}})
	assert_eq((await _run(api.post_json.bind("/v1/intent", {"a": 1})))["data"], {"n": "مرحبا"})
	assert_eq((await _run(api.get_json.bind("/v1/map")))["data"], {"n": 3.0})
	assert_eq(_seen, ["GET /v1/state HTTP/1.1", "POST /v1/intent HTTP/1.1", "GET /v1/map HTTP/1.1"])
	assert_eq([api._lines.size(), api._lines[0].opened], [1, 1], "the connection was opened once")

func test_a_dropped_line_is_opened_again_and_an_order_is_never_sent_twice() -> void:
	var api := _api()
	await _run(api.get_json.bind("/a"))
	_answers = ["close", '{"n":2}']
	assert_eq((await _run(api.get_json.bind("/b")))["data"], {"n": 2.0}, "a question is asked again")
	_answers = ["close", '{"n":9}']
	var lost: Dictionary = await _run(api.post_json.bind("/order", {}))
	assert_eq([lost["ok"], lost["status"]], [false, 0], "the server may have had it")
	assert_eq(_seen.filter(func(s: String) -> bool: return s.contains("/order")).size(), 1)

func test_nobody_there_is_no_answer() -> void:
	_server.stop()
	var api := _api()
	var reply: Dictionary = await _run(api.get_json.bind("/x"))
	assert_eq([reply["ok"], reply["status"]], [false, 0])
	assert_ne(api.last_failure["result"], HTTPRequest.RESULT_SUCCESS)
