class_name NewsDesk
extends Node
## Keeps the news: it notices what is new in the player's game (a report, a region freed, fighters who finished training), puts it in order
## (NewsModel) and hands it to the messenger, whose slip unrolls for what matters, and to the sheet. The shell gives it the time and the game's state every frame.

signal answered(news: Dictionary)

const FREED_FRESH_MS := 30 * 60 * 1000
const SLIP_REST_MS := 9000

var log := NewsLog.new()
var messenger := Messenger.new()
var word := Word.new()
var sheet := NewsSheet.new()
## Fighters who have finished training since the player last looked at the barracks.
var recruits := 0
var _recruits_at := 0
var _batch := ""
## Slips that wait for their turn; one at a time, and never two within SLIP_REST_MS.
var _slips: Array = []
var _slip_at := 0
var _settled := false
var _report := {}
var _freed := {}

func _init() -> void:
	log.arrived.connect(func(n: Dictionary) -> void:
		# What was there when the game opened waits quietly; only an army on its way speaks up.
		if n["slip"] and (_settled or n["stays"]):
			_slips.append(n))
	messenger.opened.connect(open)
	for from: Signal in [messenger.answered, sheet.answered]:
		from.connect(func(n: Dictionary) -> void:
			log.hear(n["id"])
			if String(n["go"]) == "":
				open()
			else:
				answered.emit(n))

## The sheet with all of it: read from now on.
func open() -> void:
	_slips.clear()
	log.hear_all()
	sheet.open()

func _ready() -> void:
	_batch = EraSeen.load_seen("batch")

## A short word about what the player just did, or why it could not be done.
func say(text: String) -> void:
	word.say(text)

func report(r: Dictionary, now: int) -> void:
	_report = {"report": r, "at": now}

## The player has seen the new fighters.
func greet_recruits() -> void:
	if recruits > 0:
		recruits = 0
		_batch = ""
		EraSeen.save_seen("", "batch")

## Remembers the batch under way on this device, so its end is noticed even if the game was closed meanwhile.
func _watch_training(state: Dictionary, now: int) -> void:
	var t: Variant = state.get("training")
	if t is Dictionary and int(t["endsAt"]) > now:
		var key := "%d:%d" % [int(t["endsAt"]), int(t.get("count", 0))]
		if key != _batch:
			_batch = key
			recruits = 0
			EraSeen.save_seen(key, "batch")
	elif _batch != "" and recruits == 0:
		recruits = maxi(1, int(_batch.get_slice(":", 1)))
		_recruits_at = int(_batch.get_slice(":", 0))

## The regions freed a moment ago, as NewsModel takes them.
func _watch_regions(liberations: Array, now: int) -> Array:
	var out: Array = []
	for l: Variant in liberations:
		if not l is Dictionary or l.get("until") != null or not WireCheck.is_num(l.get("heldUntil")) or float(l["heldUntil"]) <= now or now - int(l.get("from", 0)) > FREED_FRESH_MS:
			continue
		var key := "%s:%s" % [l["region"], l["from"]]
		if not _freed.has(key):
			_freed[key] = now
		var at: Variant = l.get("at")
		out.append({"region": int(l["region"]), "name": Country.name_of(int(l["region"])), "at": _freed[key], "until": float(l["heldUntil"]), "tile": Vector2i(int(at["x"]), int(at["y"])) if at is Dictionary else Vector2i(-1, -1)})
	return out

## Call every frame. `c` as NewsModel.news takes it, without what this desk knows by itself; `shown` is false while something is in the way: the
## portrait steps aside then, and the slips wait.
func tick(now: int, shown: bool, state: Dictionary, liberations: Array, c: Dictionary) -> void:
	_watch_training(state, now)
	c["now"] = now
	c["report"] = _report
	c["recruits"] = recruits
	c["recruits_at"] = _recruits_at
	c["freed"] = _watch_regions(liberations, now)
	log.take(NewsModel.news(c), now)
	_settled = _settled or shown
	messenger.visible = shown
	if not shown:
		messenger.fold()
	else:
		var danger := log.danger()
		messenger.show_state(log.waiting(), danger, float(danger.get("until", 0.0)) - now)
		if not _slips.is_empty() and not messenger.is_unrolled() and now - _slip_at > SLIP_REST_MS:
			var n: Dictionary = _slips.pop_front()
			if not log.read.has(n["id"]):
				_slip_at = now
				messenger.unroll(n)
				if n["tone"] == "danger":
					GameSound.play("alert")
	if sheet.is_open():
		log.hear_all()
		sheet.update_log(log, now)

## News not read yet.
func waiting() -> int:
	return log.waiting()
