class_name CampRaidView
extends Node3D
## The first raid in the live 3D camp (docs/camp-3d-plan.md, phase 3c): the raiders come in from the raid entry, the home soldiers
## stand at the wall and fight them, as GuideRaidModel's beats say (the server's battle). Figures only: the outcome line and the card
## are Control nodes (GuideOverlay). CampLiveView builds it per raid and frees it after the aftermath.
## A fallen figure lies a moment, then a lost one sinks into the ground and a wounded defender gets up and walks back to the barracks.

## The beats are played; the picture holds on the last one.
signal played

var _figure: Callable
var _points: Dictionary = {}
var _raiders: Array[Node3D] = []
var _defenders: Array[Node3D] = []
var _raider_fallen: Array = []
var _defender_fallen: Array = []
var _defender_lost: Array = []
var _tween: Tween

## The raid's points (metres, from the layout's guide): {wall, entries, stops, defenders, barracks} and `figure`, a Callable(role) -> Node3D.
func setup(points: Dictionary, figure: Callable) -> void:
	_points = points
	_figure = figure

## Plays the raid: every figure is made at its place, hidden until its beat, and the beats run in the server's order.
func play(raid: Dictionary, home: int) -> void:
	var count := GuideRaidModel.raiders(raid)
	var drawn := GuideRaidModel.home_drawn(home)
	for i in count:
		var node := _make(CampRaidModel.RAIDER, _entry(i), _toward_wall(_entry(i)))
		node.visible = false
		_raiders.append(node)
		_raider_fallen.append(false)
	for j in drawn:
		var at: Vector3 = _defender_point(j)
		var node := _make(CampRaidModel.DEFENDER, at, _toward(at, _entry(0)))
		_defenders.append(node)
		_defender_fallen.append(false)
		_defender_lost.append(false)
	var beats := GuideRaidModel.beats(raid, home)
	_mark_lost(beats)
	_tween = create_tween()
	var last := 0.0
	for beat: Dictionary in beats:
		var at_s := float(beat["at"])
		if at_s > last:
			_tween.tween_interval(at_s - last)
		_tween.tween_callback(_beat.bind(beat))
		last = at_s
	_tween.tween_interval(GuideRaidModel.HOLD_S)
	_tween.tween_callback(func() -> void: played.emit())

## The outcome: the defenders cheer and the raiders retreat when the wall held; the defenders fall back and the raiders cheer when not.
func outcome(held: bool) -> void:
	for i in _defenders.size():
		if not _defender_fallen[i]:
			_act(_defenders[i], CampRaidModel.outcome_action(held, CampRaidModel.DEFENDER))
			if not held:
				_walk(_defenders[i], _defenders[i].position, _retreat_of(_defenders[i].position), GuideRaidModel.WALK_S)
	for i in _raiders.size():
		if _raiders[i].visible and not _raider_fallen[i]:
			if held:
				_walk(_raiders[i], _raiders[i].position, _entry(i), GuideRaidModel.WALK_S)
			_act(_raiders[i], CampRaidModel.outcome_action(held, CampRaidModel.RAIDER))

## Frees the raid's figures.
func clear() -> void:
	queue_free()

func _beat(beat: Dictionary) -> void:
	var index := int(beat["index"])
	var kind := String(beat["kind"])
	match kind:
		"enemy_walks":
			var r := _raiders[index]
			r.visible = true
			_act(r, CampRaidModel.beat_action(kind, CampRaidModel.RAIDER))
			_walk(r, _entry(index), _stop(index), GuideRaidModel.WALK_S)
			_after(GuideRaidModel.WALK_S, r, "stand")
		"enemy_falls":
			_raider_fallen[index] = true
			_raiders[index].set_meta("down", true)
			_act(_raiders[index], CampRaidModel.beat_action(kind, CampRaidModel.RAIDER))
			_lie(_raiders[index], true, index)
			_strike(CampRaidModel.DEFENDER, index)
		"home_falls":
			_defender_fallen[index] = true
			_defenders[index].set_meta("down", true)
			_act(_defenders[index], CampRaidModel.beat_action(kind, CampRaidModel.DEFENDER))
			_lie(_defenders[index], bool(_defender_lost[index]), index)
			_strike(CampRaidModel.RAIDER, index)
		"holds", "breaks":
			var action := CampRaidModel.beat_action(kind, CampRaidModel.RAIDER)
			if action != "":
				for i in _raiders.size():
					if _raiders[i].visible and not _raider_fallen[i]:
						_act(_raiders[i], action)

## Marks the home soldiers that fall as lost or wounded, in the order they fall (CampRaidModel.lost_fallen).
func _mark_lost(beats: Array[Dictionary]) -> void:
	var share := float(Balance.data().get("battle", {}).get("lostShare", 0.0))
	var order := 0
	for beat in beats:
		if String(beat["kind"]) == "home_falls":
			_defender_lost[int(beat["index"])] = CampRaidModel.lost_fallen(order, share)
			order += 1

## One figure of `role` strikes at a beat: the first standing one from `start` (the fallen do not). Nothing when none stands.
func _strike(role: String, start: int) -> void:
	var list := _defenders if role == CampRaidModel.DEFENDER else _raiders
	var fallen := _defender_fallen if role == CampRaidModel.DEFENDER else _raider_fallen
	var who := CampRaidModel.standing_index(fallen, start)
	if who < 0 or who >= list.size() or not list[who].visible:
		return
	_act(list[who], "attack")
	_after(CampRaidModel.STRIKE_S, list[who], "stand")

## A fallen figure lies on the ground for LIE_S, then goes: a lost one sinks into the ground and is hidden; a wounded defender
## gets up (the fall clip played backwards) and walks back toward the barracks.
func _lie(node: Node3D, lost: bool, index: int) -> void:
	var tw := create_tween()
	tw.tween_interval(CampRaidModel.LIE_S)
	if lost:
		tw.tween_property(node, "position:y", node.position.y - CampRaidModel.SINK_M, CampRaidModel.SINK_S)
		tw.tween_callback(func() -> void: node.visible = false)
	else:
		tw.tween_callback(_get_up.bind(node, index))

## A wounded defender gets up: the fall clip plays backwards, then it stands and walks back to the barracks.
func _get_up(node: Node3D, index: int) -> void:
	if not is_instance_valid(node) or not node.visible:
		return
	var seconds := _play_back(node, CampRaidModel.FALL_ACTION)
	var tw := create_tween()
	tw.tween_interval(seconds)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(node):
			return
		node.remove_meta("down")
		_defender_fallen[index] = false
		_act(node, "idle")
		_walk(node, node.position, CampRaidModel.wounded_target(node.position, _points.get("barracks", node.position)), CampRaidModel.WOUNDED_WALK_S))

## Plays a figure's clip from its end back to its start (a figure rising from the fall). Returns the clip's length in seconds (0 when
## the model has none).
func _play_back(node: Node3D, action: String) -> float:
	var seconds := 0.0
	for p in node.find_children("*", "AnimationPlayer", true, false):
		var player := p as AnimationPlayer
		if player.has_animation(action):
			seconds = player.get_animation(action).length
			player.play(action, -1.0, -1.0, true)
	return seconds

## Plays `action` on a figure after `seconds`; "stand" is the idle pose. A figure that has fallen (meta "down") stays down: a strike
## that ends after the figure fell does not stand it up.
func _after(seconds: float, node: Node3D, action: String) -> void:
	var tw := create_tween()
	tw.tween_interval(seconds)
	tw.tween_callback(func() -> void:
		if is_instance_valid(node) and node.visible and not node.has_meta("down"):
			_act(node, "idle" if action == "stand" else action))

## A figure that moves from `from` to `to` over `seconds`, facing the way it goes.
func _walk(node: Node3D, from: Vector3, to: Vector3, seconds: float) -> void:
	node.position = from
	node.rotation.y = IsoPathMath.yaw_for_direction(_dir(from, to))
	var tw := create_tween()
	tw.tween_property(node, "position", to, seconds)

## A new figure of a role at a place, facing `heading` (metres, x and z).
func _make(role: String, at: Vector3, heading: Vector2) -> Node3D:
	var node := _figure.call(role) as Node3D
	if node == null:
		node = Node3D.new()
	add_child(node)
	node.position = at
	node.rotation.y = IsoPathMath.yaw_for_direction(heading.normalized()) if heading.length_squared() > 1e-8 else 0.0
	return node

## Plays a figure's action when its model has it (an action it lacks is ignored).
func _act(node: Node3D, action: String) -> void:
	if action == "":
		return
	for p in node.find_children("*", "AnimationPlayer", true, false):
		var player := p as AnimationPlayer
		if player.has_animation(action):
			player.play(action)

func _entry(index: int) -> Vector3:
	return _ring("entries", index)

func _stop(index: int) -> Vector3:
	return _ring("stops", index)

func _defender_point(index: int) -> Vector3:
	return _ring("defenders", index)

func _ring(key: String, index: int) -> Vector3:
	var list: Array = _points.get(key, [])
	if list.is_empty():
		return Vector3.ZERO
	return list[CampRaidModel.ring_index(index, list.size())]

func _toward_wall(from: Vector3) -> Vector2:
	return _dir(from, _points.get("wall", Vector3.ZERO))

func _toward(from: Vector3, to: Vector3) -> Vector2:
	return _dir(from, to)

func _retreat_of(at: Vector3) -> Vector3:
	var away := _dir(_points.get("wall", Vector3.ZERO), at)
	return at + Vector3(away.x, 0.0, away.y) * CampRaidModel.RETREAT_M

## The walk direction on the ground (x, z) from one point to another.
static func _dir(from: Vector3, to: Vector3) -> Vector2:
	return Vector2(to.x - from.x, to.z - from.z)
