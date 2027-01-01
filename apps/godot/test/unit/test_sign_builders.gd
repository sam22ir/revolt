extends GutTest
## Soldiers building for the alliance stay until it is done: nothing counts down to their return.

func _crew(extra := {}) -> Dictionary:
	return {"id": "w", "work": {"building": "academy"}, "target": {"npcId": "site:academy", "level": 0, "x": 5, "y": 5}, "from": {"x": 1, "y": 1}, "troops": {"infantry": 9}, "departAt": 0, "arriveAt": 1000, "returnAt": 5_184_001_000, "outcome": null}.merged(extra, true)

func test_the_marches_sign_says_they_work_and_follows_the_others() -> void:
	var on_way: Dictionary = SignModel.signs({"marches": [_crew()]}, {}, 400)[3]
	assert_eq([on_way["state"], on_way["left"]], ["busy", 600])
	var there: Dictionary = SignModel.signs({"marches": [_crew()]}, {}, 2000)[3]
	assert_eq([there["state"], there["count"], SignModel.text(there)], ["working", 1, Loc.t("together.atWork")])
	var column := {"id": "a", "target": {}, "departAt": 0, "arriveAt": 5000, "returnAt": 9000}
	var both: Dictionary = SignModel.signs({"marches": [_crew(), column]}, {}, 2000)[3]
	assert_eq([both["state"], both["count"], both["left"]], ["busy", 2, 3000])
	var home: Dictionary = SignModel.signs({"marches": [_crew({"leaveSiteAt": 2000, "returnAt": 3000, "outcome": {"result": "target_gone"}})]}, {}, 2500)[3]
	assert_eq([home["state"], home["left"]], ["busy", 500])
