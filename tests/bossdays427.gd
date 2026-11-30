extends Node
## (#427) How hard a boss day is for a man on the autopilot: the campaign's own bout, as the game brings it (the gate, the stage's gear, the entrance), the player a sword and a round
## shield, headless (`godot --headless --fixed-fps 120 -- --probe bossdays427`, a few seconds to a minute a run). What it was made to answer: where the myth pack's foes (Talos, the Nemean
## Lion, the Phoenix, Medusa) stand against the bosses of the ladder and those they replaced (put the old four back in Ladder.BOUTS to run these against them): the share of the runs
## won, how long they took, what they cost him (his life gone at the worst, the blows he took and their joules), how many ended in stone.
## It reads from the environment: PAIRS "stage:bout,..." (the stage's gear and the ladder's bout; 0 for the stage's own, 28:32 the Minotaur in the gear of the 28th), SEEDS "7,8,9", CAP_S (the
## longest a fight may go, 150), MAIN / OFF (his weapons), ARMOR "helmet,manica,greaves,lorica", STEEL=1 (his weapons tempered as a late stage's foes carry theirs), DIFF (his skill, 0.9),
## NOGAZE=1 (the stare of Medusa and the Basilisk never laid: what the foe is without it; the autopilot does not step out of the line, as a player does).
## (The autopilot is not a player: it does not dodge, tread the Phoenix's ashes or look for Talos' nail. The numbers rank the bouts against one another; they do not say how hard one is.)

func _ready() -> void:
	var pairs := (OS.get_environment("PAIRS") if OS.get_environment("PAIRS") != "" else "28:0,36:0,44:0,48:0").split(",")
	var seeds := (OS.get_environment("SEEDS") if OS.get_environment("SEEDS") != "" else "7,8,9").split(",")
	var cap_s := float(OS.get_environment("CAP_S")) if OS.get_environment("CAP_S") != "" else 150.0
	var diff := float(OS.get_environment("DIFF")) if OS.get_environment("DIFF") != "" else 0.9
	var lo := {"main": OS.get_environment("MAIN") if OS.get_environment("MAIN") != "" else "gladius", "off": OS.get_environment("OFF") if OS.get_environment("OFF") != "" else "roundShield"}
	if OS.get_environment("ARMOR") != "":
		lo["armor"] = Array(OS.get_environment("ARMOR").split(","))
	if OS.get_environment("STEEL") != "":
		# (the weapons as a Champion's stage's foes carry them: the iron and bronze of the presets turned to steel)
		lo["main"] = Match.temper(Data.preset(String(lo.main)), "steel")
		if String(lo.off) != "":
			lo["off"] = Match.temper(Data.preset(String(lo.off)), "steel")
	var nogaze := OS.get_environment("NOGAZE") != ""   # (the stare's line never laid: what the foe is without it)
	Combat.canonical = true
	for pair in pairs:
		var stg := int(pair.get_slice(":", 0))
		var bt := int(pair.get_slice(":", 1))
		var wins := 0
		var lost := 0
		var stoned := 0
		var capped := 0
		var times := []
		var costs := []
		var js := []
		var hits_on := []
		var left := []
		var foe_name := ""
		for sd_s in seeds:
			var sd := int(sd_s)
			seed(sd)
			var m := Match.new()
			add_child(m)
			var res := {}
			m.finished.connect(func(r): res.merge(r, true))
			m.setup({"mode": "campaign", "stage": stg, "bout": bt, "headless": true, "autopilot": true, "autopilot_diff": diff, "loadout": lo, "seed": sd, "decrees": [], "hazards": []})
			var man: Fighter = m.me.f
			foe_name = String(m.stage_info.get("foe_name", "?"))
			var st := {"hits": 0, "J": 0.0}
			m.combat.hit.connect(func(h):
				if h.get("char") == man and h.get("attacker") != man:
					st.hits += 1
					st.J += float(h.get("J", 0.0)))
			var worst := 1.0
			var t_end := -1.0
			var first_stone := -1.0
			var was_stone := false
			for i in int(cap_s * 120.0):
				await get_tree().physics_frame
				if not is_instance_valid(man):
					break
				worst = minf(worst, man.vitality())
				if nogaze and not m.gaze.sources.is_empty():
					m.gaze.sources.clear()
				if man.stone_n > 0 and first_stone < 0.0:
					first_stone = i / 120.0
				was_stone = was_stone or man.petrified
				if m.over:
					t_end = i / 120.0
					break
			var foes_left := 0.0
			for e in m.enemies():
				if is_instance_valid(e.f) and e.f.alive:
					foes_left = maxf(foes_left, e.f.vitality())
			var outcome := "cap"
			if t_end >= 0.0:
				outcome = "WON" if bool(res.get("won", false)) else ("STONE" if was_stone else "lost")
			if outcome == "WON":
				wins += 1
			elif outcome == "lost" or outcome == "STONE":
				lost += 1
				if outcome == "STONE":
					stoned += 1
			else:
				capped += 1
			times.append(t_end if t_end >= 0.0 else cap_s)
			costs.append(1.0 - worst)
			js.append(float(st.J))
			hits_on.append(int(st.hits))
			left.append(foes_left)
			print("SURVEY stage %d bout %d (%s) seed %d: %s at %.1f s, his life gone at the worst %.0f%%, %d blows on him (%.0f J), the foe's life left %.0f%%, first stone limb %s" % [stg, bt, foe_name, sd, outcome, t_end if t_end >= 0.0 else cap_s, (1.0 - worst) * 100.0, int(st.hits), float(st.J), foes_left * 100.0, ("%.1f s" % first_stone) if first_stone >= 0.0 else "never"])
			m.queue_free()
			for i in 6:
				await get_tree().physics_frame
		var n := float(seeds.size())
		var tm := 0.0
		var cm := 0.0
		var jm := 0.0
		var hm := 0.0
		var lm := 0.0
		for i in seeds.size():
			tm += float(times[i])
			cm += float(costs[i])
			jm += float(js[i])
			hm += float(hits_on[i])
			lm += float(left[i])
		print("SURVEY== stage %d bout %d (%s): won %d, lost %d (%d of them turned to stone), capped %d of %d | mean time %.1f s, life gone %.0f%%, blows on him %.1f (%.0f J), foe left %.0f%%" % [stg, bt, foe_name, wins, lost, stoned, capped, seeds.size(), tm / n, cm / n * 100.0, hm / n, jm / n, lm / n * 100.0])
	get_tree().quit()
