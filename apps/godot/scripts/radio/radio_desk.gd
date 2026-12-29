class_name RadioDesk
extends Node
## Keeps what the radio says: it notices what is new in the player's game (a report, a region freed, fighters who finished training, a refusal
## to explain), puts it in order (RadioModel) and feeds the bar and the log. The shell gives it the time and the game's state every frame.

signal answered(news: Dictionary)

const FREED_FRESH_MS := 30 * 60 * 1000

var log := RadioLog.new()
var bar := RadioBar.new()
var sheet := RadioSheet.new()
## Fighters who have finished training since the player last looked at the barracks.
var recruits := 0
var _recruits_at := 0
var _batch := ""
var _note := {}
var _report := {}
var _freed := {}

func _init() -> void:
	log.arrived.connect(func(_n: Dictionary) -> void: pass)
	bar.log_requested.connect(sheet.open)
	bar.put_away.connect(log.hear)
	for from: Signal in [bar.answered, sheet.answered]:
		from.connect(func(n: Dictionary) -> void:
			if not n["stays"]:
				log.hear(n["id"])
			answered.emit(n))

func _ready() -> void:
	_batch = EraSeen.load_seen("batch")

## A word that explains itself and goes (why the alliance could not be asked).
func say(text: String, now: int, icon := "info") -> void:
	_note = {"text": text, "at": now, "icon": icon}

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

## The regions freed a moment ago, as RadioModel takes them.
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

## Call every frame. `c` as RadioModel.news takes it, without what this desk knows by itself; `shown` is false while something is in the way, and the
## news waits.
func tick(now: int, shown: bool, state: Dictionary, liberations: Array, c: Dictionary) -> void:
	_watch_training(state, now)
	if not shown and not _report.is_empty() and now - int(_report["at"]) < RadioModel.REPORT_MS:
		_report["at"] = now
	c["now"] = now
	c["note"] = _note
	c["report"] = _report
	c["recruits"] = recruits
	c["recruits_at"] = _recruits_at
	c["freed"] = _watch_regions(liberations, now)
	log.take(RadioModel.news(c), now)
	bar.show_news(log.current() if shown else {}, log.waiting())
	if sheet.is_open():
		sheet.update_log(log, now)

## News nobody has put away: the radio in the camp hums while there are any.
func waiting() -> int:
	return log.waiting()
