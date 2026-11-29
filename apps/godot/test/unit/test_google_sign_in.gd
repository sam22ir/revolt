extends GutTest
## GoogleSignIn against a fake plugin: tokens and failures come out as signals, failures are tagged as cancelled or not.

class FakePlugin:
	extends Object
	signal signInSuccess(id_token: String)
	signal signInFailure(code: String)
	var asked_with := ""
	func signIn(client_id: String) -> void:
		asked_with = client_id

func _node(plugin: FakePlugin) -> GoogleSignIn:
	var g: GoogleSignIn = add_child_autofree(GoogleSignIn.new())
	g.use_plugin(plugin)
	return g

func test_without_the_plugin_it_is_unavailable_and_says_why() -> void:
	var g: GoogleSignIn = add_child_autofree(GoogleSignIn.new())
	g.setup()
	assert_false(g.available())
	assert_ne(g.why_unavailable(), "")

func test_the_client_id_is_never_empty() -> void:
	assert_ne(GoogleSignIn.client_id(), "")

func test_sign_in_asks_the_plugin_with_the_web_client_id() -> void:
	var plugin := FakePlugin.new()
	var g := _node(plugin)
	g.sign_in()
	assert_eq(plugin.asked_with, GoogleSignIn.client_id())
	plugin.free()

func test_a_token_from_the_plugin_is_passed_on() -> void:
	var plugin := FakePlugin.new()
	var g := _node(plugin)
	watch_signals(g)
	plugin.signInSuccess.emit("abc")
	assert_signal_emitted_with_parameters(g, "id_token_received", ["abc"])
	plugin.free()

func test_a_cancel_is_flagged_and_a_failure_carries_its_code() -> void:
	var plugin := FakePlugin.new()
	var g := _node(plugin)
	watch_signals(g)
	plugin.signInFailure.emit("cancelled|")
	assert_signal_emitted_with_parameters(g, "failed", [true, "cancelled|"])
	plugin.signInFailure.emit("NoCredentialException|none")
	assert_signal_emitted_with_parameters(g, "failed", [false, "NoCredentialException|none"], 1)
	assert_push_error("sign-in failed: NoCredentialException|none")
	plugin.free()
