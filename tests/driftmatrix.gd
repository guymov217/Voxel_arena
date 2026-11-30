extends Node
## Does a man with nobody touching him stay where he is? (the owner's #426 and #429: "the player drifts to the left when he stands without moving": a problem that must never come back, in any stance.)
## A PLAYER's man (the match's own, kind local: Fighter.player, the one the idle rule is for) with no key down, for every weapon preset there is, in two parts:
##   guards: three off hands (none, a round shield, a scutum) and six places his hands may be left in (as last aimed: a player's hands stay), 2 s to settle and then SECS (6) s watched;
##   shoves: two off hands (none, a round shield), four directions and two strengths (JS, 60 and 200 N s), 3 s to find his feet and then 3 s watched.
## A man fails if, while he stands (a man knocked down is not counted), he goes farther than 0.2 m or his speed over the watch averages more than 0.12 m/s (a walk that goes on is 0.4 m/s and more; a heavy
## weapon's idle sway peaks at 0.3 m/s for a moment and goes nowhere, and is not a drift), and the probe's exit code is 1 if any did.
## `-- --probe driftmatrix`, or the four processes of tools/drift_matrix.sh (SHARD of SHARDS; STANCE: the setting's word, light as the game has it, or off; WHAT: guards, shoves or both (both);
## ONLY: weapon ids, comma separated; SECS). Output lines: DRIFT <main> <off> <guard> <m> <max m/s> <left m> ...  and  SHOVE <main> <off> <dir> <N s> <m> <max m/s> ...

const GUARDS := {
	"rest": [{"x": 0.1, "y": 0.15}, {"x": -0.35, "y": 0.1}],
	"video": [{"x": 0.35, "y": 0.95}, {"x": -0.25, "y": 0.55}],
	"high": [{"x": 0.2, "y": 1.3}, {"x": -0.35, "y": 0.1}],
	"right": [{"x": 1.0, "y": 0.3}, {"x": -0.35, "y": 0.1}],
	"left": [{"x": -0.8, "y": 0.4}, {"x": -0.35, "y": 0.1}],
	"both_up": [{"x": 0.3, "y": 1.0}, {"x": -0.3, "y": 1.0}],
}
const DIRS := {"x+": Vector3(1, 0, 0), "x-": Vector3(-1, 0, 0), "z+": Vector3(0, 0, 1), "z-": Vector3(0, 0, -1)}
const DRIFT_M := 0.2
const DRIFT_MEAN := 0.12

## A fresh match in training (no foe) with the kit, the player's man in it; his hands where `guard` says.
func _match(k: String, off: String) -> Match:
	Save.reset()
	seed(7)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": [], "loadout": {"main": k, "off": off}})
	return m

func _ready() -> void:
	var shards := maxi(1, int(OS.get_environment("SHARDS")))
	var shard := int(OS.get_environment("SHARD"))
	var secs := float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 6.0
	var word := OS.get_environment("STANCE") if OS.get_environment("STANCE") != "" else "light"
	var what := OS.get_environment("WHAT") if OS.get_environment("WHAT") != "" else "both"
	var js := PackedFloat64Array()
	for s in (OS.get_environment("JS") if OS.get_environment("JS") != "" else "60,200").split(","):
		js.append(float(s))
	Fighter.stance_default_word = word
	var only := OS.get_environment("ONLY")
	var keys: Array = Data.presets.keys()
	keys.sort()
	var n := 0
	var runs := 0
	var bad := 0
	var worst := 0.0
	for k in keys:
		if only != "" and not only.split(",").has(k):
			continue
		if what != "shoves":
			for off in ["", "roundShield", "scutum"]:
				for g in GUARDS:
					n += 1
					if n % shards != shard:
						continue
					var m := _match(k, off)
					var f: Fighter = m.me.f
					var yaw0 := f.yaw
					var guard: Array = GUARDS[g]
					m.me.drive = func(_e): return {"main": guard[0], "off": guard[1], "look": {"yaw": yaw0, "pitch": 0.0}}
					for i in 240:
						await get_tree().physics_frame
					var p0: Vector3 = f.torso.global_position
					var maxsp := 0.0
					var sum := 0.0
					var cnt := int(secs * 4.0)
					for i in cnt:
						for j in 30:
							await get_tree().physics_frame
						var sp := Vector2(f.torso.linear_velocity.x, f.torso.linear_velocity.z).length()
						maxsp = maxf(maxsp, sp)
						sum += sp
					var d: Vector3 = f.torso.global_position - p0
					var dist := Vector2(d.x, d.z).length()
					var loc: Vector3 = Quaternion(Vector3.UP, yaw0).inverse() * d
					runs += 1
					worst = maxf(worst, dist)
					var fail: bool = (dist > DRIFT_M or sum / float(cnt) > DRIFT_MEAN) and f.state == "stand"
					bad += 1 if fail else 0
					print("DRIFT %s %s %s %.2f m, mean %.2f max %.2f m/s, left %+.2f two=%s state=%s%s" % [k, off if off != "" else "-", g, dist, sum / float(cnt), maxsp, loc.x, str(f.two_handed), f.state, " FAIL" if fail else ""])
					m.queue_free()
					await get_tree().physics_frame
		if what != "guards":
			for off in ["", "roundShield"]:
				for dn in DIRS:
					for j in js:
						n += 1
						if n % shards != shard:
							continue
						var m2 := _match(k, off)
						var f2: Fighter = m2.me.f
						var yaw2 := f2.yaw
						m2.me.drive = func(_e): return {"main": GUARDS.rest[0], "off": GUARDS.rest[1], "look": {"yaw": yaw2, "pitch": 0.0}}
						for i in 240:
							await get_tree().physics_frame
						f2.torso.apply_central_impulse(Quaternion(Vector3.UP, yaw2) * (DIRS[dn] as Vector3) * j)
						for i in 360:
							await get_tree().physics_frame
						var q0: Vector3 = f2.torso.global_position
						var maxsp2 := 0.0
						var sum2 := 0.0
						for i in 12:
							for jj in 30:
								await get_tree().physics_frame
							var sp2 := Vector2(f2.torso.linear_velocity.x, f2.torso.linear_velocity.z).length()
							maxsp2 = maxf(maxsp2, sp2)
							sum2 += sp2
						var d2: Vector3 = f2.torso.global_position - q0
						var dist2 := Vector2(d2.x, d2.z).length()
						runs += 1
						worst = maxf(worst, dist2)
						var fail2: bool = (dist2 > DRIFT_M or sum2 / 12.0 > DRIFT_MEAN) and f2.state == "stand"
						bad += 1 if fail2 else 0
						print("SHOVE %s %s %s %d N s: %.2f m, mean %.2f max %.2f m/s, %s two=%s%s" % [k, off if off != "" else "-", dn, int(j), dist2, sum2 / 12.0, maxsp2, f2.state, str(f2.two_handed), " FAIL" if fail2 else ""])
						m2.queue_free()
						await get_tree().physics_frame
	print("DRIFTMATRIX shard %d of %d: %d runs, worst %.2f m, %d men still going (stance %s)" % [shard, shards, runs, worst, bad, word])
	get_tree().quit(1 if bad > 0 else 0)
