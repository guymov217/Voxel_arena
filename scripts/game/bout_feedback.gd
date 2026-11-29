class_name BoutFeedback
extends RefCounted
## The player's word on how hard a campaign bout was ("too easy", "just right", "too hard"), asked on the bout's report and kept in his own save, so that the campaign's difficulty can be
## set by what players say and not by guessing: a table by stage (how many rated it each way, how many won it, how long it took) that he can see in the options and copy to send, and that
## the diagnostic test's report carries. Nothing leaves the computer by itself. DOM-free: Menu asks and shows, this keeps, counts and writes.

const KEEP := 300                       # the last verdicts a save keeps
const EASY := -1
const RIGHT := 0
const HARD := 1
## The three answers, by verdict + 1 (the report's buttons; English here, shown through the translations).
const LABELS := ["Too easy", "Just right", "Too hard"]

static func _num(v, d := 0.0) -> float:
	return float(v) if (v is int or v is float) and is_finite(float(v)) else d

## The verdicts of a save as they may be used: [{id, st, v, won, t, n}] (the bout's id, its stage, the verdict -1/0/1, whether the party won, its seconds, the men in the party), what is not a
## verdict dropped, the last KEEP kept.
static func clean(v) -> Array:
	var out := []
	if not (v is Array):
		return out
	for e in v:
		if not (e is Dictionary):
			continue
		var verdict := int(_num(e.get("v"), 99.0))
		var stage := int(_num(e.get("st"), 0.0))
		if verdict < EASY or verdict > HARD or stage < 1 or stage > 999:
			continue
		out.append({"id": int(_num(e.get("id"), 0.0)), "st": stage, "v": verdict, "won": bool(e.get("won", false)),
			"t": clampi(int(_num(e.get("t"), 0.0)), 0, 99999), "n": clampi(int(_num(e.get("n"), 1.0)), 1, 8)})
	return out.slice(maxi(0, out.size() - KEEP))

## `list` with this bout's verdict: a bout rated again (the same `id`) has its word changed (a man may change his mind on the report), a new one is added at the end.
static func rate(list, id: int, stage: int, verdict: int, won: bool, secs: float, men: int) -> Array:
	var out := clean(list)
	var e := {"id": id, "st": clampi(stage, 1, 999), "v": clampi(verdict, EASY, HARD), "won": won, "t": clampi(int(secs), 0, 99999), "n": clampi(men, 1, 8)}
	if id != 0:
		for i in out.size():
			if int(out[i].id) == id:
				out[i] = e
				return out
	out.append(e)
	return out.slice(maxi(0, out.size() - KEEP))

## The verdict given to the bout `id` in `list`, or 99 when it has none (the report's buttons show it).
static func verdict_of(list, id: int) -> int:
	if id != 0:
		for e in clean(list):
			if int(e.id) == id:
				return int(e.v)
	return 99

## By stage, in stage order: [{st, n (rated), easy, right, hard, won (how many of them the party won), secs (the mean time of them)}].
static func by_stage(list) -> Array:
	var rows := {}
	for e in clean(list):
		var st := int(e.st)
		if not rows.has(st):
			rows[st] = {"st": st, "n": 0, "easy": 0, "right": 0, "hard": 0, "won": 0, "secs": 0}
		var r: Dictionary = rows[st]
		r.n = int(r.n) + 1
		var key := "easy" if int(e.v) == EASY else ("hard" if int(e.v) == HARD else "right")
		r[key] = int(r[key]) + 1
		if bool(e.won):
			r.won = int(r.won) + 1
		r.secs = int(r.secs) + int(e.t)
	var out := rows.values()
	out.sort_custom(func(a, b): return int(a.st) < int(b.st))
	for r in out:
		r.secs = int(roundf(float(r.secs) / float(maxi(1, int(r.n)))))
	return out

## What all of them say: {n, easy, right, hard, won}.
static func totals(list) -> Dictionary:
	var out := {"n": 0, "easy": 0, "right": 0, "hard": 0, "won": 0}
	for r in by_stage(list):
		for k in out:
			out[k] = int(out[k]) + int(r[k])
	return out

## Which way the players lean on a stage: -1 (all of them found it too easy) to 1 (all too hard); 0 when nobody rated it.
static func lean(row: Dictionary) -> float:
	var n := int(row.get("n", 0))
	return float(int(row.get("hard", 0)) - int(row.get("easy", 0))) / float(n) if n > 0 else 0.0

## The table as plain text, in English whatever the language of the game (it is copied and sent): a row to each stage, then the total.
static func table_text(list) -> String:
	var rows := by_stage(list)
	if rows.is_empty():
		return ""
	var lines := PackedStringArray()
	lines.append("stage  rated  easy  right  hard   won  mean time")
	for r in rows:
		lines.append("%5d  %5d  %4d  %5d  %4d  %4d  %9s" % [int(r.st), int(r.n), int(r.easy), int(r.right), int(r.hard), int(r.won), BoutReport.clock(float(r.secs))])
	var t := totals(list)
	lines.append("total  %5d  %4d  %5d  %4d  %4d" % [int(t.n), int(t.easy), int(t.right), int(t.hard), int(t.won)])
	return "\n".join(lines)
