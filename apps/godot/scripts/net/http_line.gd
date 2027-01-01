class_name HttpLine
extends RefCounted
## One connection to the server that stays open between requests, worked by a thread of its own. A new connection for every press costs a
## phone three or four trips to the server before the first word is said (the name, the connection, the encryption), and HTTPRequest takes a
## frame for each step besides: that was most of what a player waited for. One request at a time; Api holds a few of these.

## A line left alone this long is opened anew: what lies between may have dropped it without a word.
const IDLE_MS := 90_000
const STEP_USEC := 1500


class Job:
	extends RefCounted
	signal done(answer: Dictionary)
	var method: HTTPClient.Method
	var path := ""
	var headers: PackedStringArray
	var payload := ""
	var timeout_ms := 20_000

	## {"result": HTTPRequest.Result, "status": int, "body": PackedByteArray}
	func finish(answer: Dictionary) -> void:
		done.emit(answer)


var _host := ""
var _port := -1
var _tls := false
var _client := HTTPClient.new()
var _thread := Thread.new()
var _mutex := Mutex.new()
var _wake := Semaphore.new()
var _jobs: Array[Job] = []
var _quit := false
var _stale := false
var _used_ms := -IDLE_MS
## How many connections it has opened (for tests).
var opened := 0

func _init(base_url: String) -> void:
	_tls = base_url.begins_with("https://")
	var rest := base_url.get_slice("://", 1).get_slice("/", 0)
	_host = rest.get_slice(":", 0)
	_port = int(rest.get_slice(":", 1)) if rest.contains(":") else (443 if _tls else 80)
	_thread.start(_work)

## Requests that wait or run on it now.
var waiting := 0

func send(job: Job) -> void:
	waiting += 1
	job.done.connect(func(_a: Dictionary) -> void: waiting -= 1, CONNECT_ONE_SHOT)
	_mutex.lock()
	_jobs.append(job)
	_mutex.unlock()
	_wake.post()

## The next request opens the line anew (the app was away, or the network changed).
func drop() -> void:
	_mutex.lock()
	_stale = true
	_mutex.unlock()

func close() -> void:
	_mutex.lock()
	_quit = true
	_mutex.unlock()
	_wake.post()
	if _thread.is_started():
		_thread.wait_to_finish()

func _quitting() -> bool:
	_mutex.lock()
	var q := _quit
	_mutex.unlock()
	return q

func _work() -> void:
	while true:
		_wake.wait()
		if _quitting():
			return
		_mutex.lock()
		var job: Job = _jobs.pop_front()
		var stale := _stale
		_stale = false
		_mutex.unlock()
		if job == null:
			continue
		if stale:
			_client.close()
		var answer := _ask(job)
		# A question may be asked again when the kept line turns out to be dead. An order may not: the server could have had it.
		if answer["result"] == HTTPRequest.RESULT_CONNECTION_ERROR and answer["kept"] and job.method == HTTPClient.METHOD_GET:
			answer = _ask(job)
		_used_ms = Time.get_ticks_msec()
		job.finish.call_deferred(answer)

static func _no(result: int, kept := false) -> Dictionary:
	return {"result": result, "status": 0, "body": PackedByteArray(), "kept": kept}

func _ask(job: Job) -> Dictionary:
	var until := Time.get_ticks_msec() + job.timeout_ms
	_client.poll()
	var kept := _client.get_status() == HTTPClient.STATUS_CONNECTED and Time.get_ticks_msec() - _used_ms < IDLE_MS
	if not kept:
		var no := _open(until)
		if no != HTTPRequest.RESULT_SUCCESS:
			_client.close()
			return _no(no)
	if _client.request(job.method, job.path, job.headers, job.payload) != OK:
		_client.close()
		return _no(HTTPRequest.RESULT_CONNECTION_ERROR, kept)
	while _client.get_status() == HTTPClient.STATUS_REQUESTING:
		if not _step(until):
			_client.close()
			return _no(HTTPRequest.RESULT_TIMEOUT)
	if not _client.has_response():
		_client.close()
		return _no(HTTPRequest.RESULT_CONNECTION_ERROR, kept)
	var status := _client.get_response_code()
	var zipped := false
	for h: String in _client.get_response_headers():
		zipped = zipped or (h.to_lower().begins_with("content-encoding:") and h.to_lower().contains("gzip"))
	var body := PackedByteArray()
	while _client.get_status() == HTTPClient.STATUS_BODY:
		var part := _client.read_response_body_chunk()
		if not part.is_empty():
			body.append_array(part)
		elif not _step(until):
			_client.close()
			return _no(HTTPRequest.RESULT_TIMEOUT)
	if _client.get_status() not in [HTTPClient.STATUS_CONNECTED, HTTPClient.STATUS_DISCONNECTED]:
		_client.close()
		return _no(HTTPRequest.RESULT_CONNECTION_ERROR)
	if zipped and not body.is_empty():
		body = body.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	return {"result": HTTPRequest.RESULT_SUCCESS, "status": status, "body": body, "kept": kept}

func _open(until: int) -> int:
	_client.close()
	opened += 1
	if _client.connect_to_host(_host, _port, TLSOptions.client() if _tls else null) != OK:
		return HTTPRequest.RESULT_CANT_CONNECT
	while _client.get_status() in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING]:
		if not _step(until):
			return HTTPRequest.RESULT_TIMEOUT
	match _client.get_status():
		HTTPClient.STATUS_CONNECTED:
			return HTTPRequest.RESULT_SUCCESS
		HTTPClient.STATUS_CANT_RESOLVE:
			return HTTPRequest.RESULT_CANT_RESOLVE
		HTTPClient.STATUS_TLS_HANDSHAKE_ERROR:
			return HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR
	return HTTPRequest.RESULT_CANT_CONNECT

## Waits a moment and looks again. False when the time is up, or the game is closing.
func _step(until: int) -> bool:
	OS.delay_usec(STEP_USEC)
	_client.poll()
	return Time.get_ticks_msec() < until and not _quitting()
