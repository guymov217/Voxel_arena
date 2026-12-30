extends RefCounted
## The host owns a single invitation. Each player owns their own trophy wall.
const WINDOW := 16
const PERSONAL := "personal_story"

static func _key(coop: bool) -> String:
	return "coop_story" if coop else "story"

static func _read(key: String) -> Dictionary:
	var value = Save.get_value(key, {})
	return value.duplicate(true) if value is Dictionary else {}

static func ordinary(en: Dictionary) -> bool:
	var kind := String(en.get("e", ""))
	return kind != "" and kind != "emperor" and not en.get("boss", false) and not en.has("name") and not en.has("beast") and MonsterLook.look_of(kind) == "" and float(Data.enemy_type(kind).get("mods", {}).get("bodyScale", 1.0)) <= 1.3

static func rival_for(stage: int, bout: int, coop: bool) -> Dictionary:
	var invite := _read(_key(coop))
	var age := stage - int(invite.get("stage", stage))
	if not invite.get("invited", false) or age < 3 or age > WINDOW:
		return {}
	# Only authored slots count. Crowd and party extras are already appended when place runs.
	var card := Ladder.bout(bout)
	for wave in ["foes", "late"]:
		var foes: Array = card.get(wave, [])
		for i in foes.size():
			if ordinary(foes[i]) and foes[i].e == invite.get("kind", ""):
				invite["late"] = wave == "late"
				invite["index"] = i
				return invite
	return {}

static func place(info: Dictionary, rival: Dictionary) -> void:
	if rival.is_empty():
		return
	var foes: Array = info.late if rival.late else info.rounds[0]
	var i := int(rival.index)
	if i >= 0 and i < foes.size() and ordinary(foes[i]) and foes[i].e == rival.kind:
		foes[i]["rival"] = rival

static func add_scar(f) -> void:
	# Tint a diagonal row on one cheek. A cosmetic mark must not remove hit voxels.
	var head: VoxelPart = f.head
	if not head:
		return
	var touched := []
	for i in head.fx.size():
		var p := head.local_of(i)
		if p.z > 0.045 and p.y >= -0.062 and p.y < 0.014 and absf(p.x - 0.055 - p.y * 0.46) < 0.011:
			head.colors[i] = head.colors[i].lerp(Color("963c39"), 0.87)
			touched.append(i)
	if not touched.is_empty():
		head.refresh_colors(touched)

static func candidate(enemies: Array, stage: int) -> Dictionary:
	var first := {}
	var best := 0x7fffffff
	for e in enemies:
		if int(e.id) >= best or not e.get("yielded", false) or e.kind != "bot" or e.get("boss", false):
			continue
		var spec: Dictionary = e.spec
		if not spec.has("story_kind") or spec.get("rival", false):
			continue
		var f = e.f
		# Social yields only after BOTH hands stop working. Two fractures with
		# attached limbs can be set. A hook, amputation or death cannot be undone.
		if not is_instance_valid(f) or not f.alive or f.dying > 0.0 or not f.arm_broken("R") or not f.arm_broken("L"):
			continue
		if f.parts.any(func(p): return p.severed or p.hanging or p.missing or p.stone or p.prosthetic != ""):
			continue
		best = int(e.id)
		first = {"name": f.display_name, "slot": int(f.slot), "kind": spec.story_kind,
			"mark": "cheek", "stage": stage, "invited": false}
	return first

static func rival(coop: bool) -> Dictionary:
	return _read(_key(coop))

static func decide(coop: bool, accept: bool) -> void:
	if Net.active() and not Net.is_host():
		return
	var card := rival(coop)
	if card.is_empty() or card.get("invited", false):
		return
	if accept:
		card.invited = true
		Save.set_value(_key(coop), card)
	else:
		Save.erase(_key(coop))

static func _settle_rival(result: Dictionary, coop: bool) -> String:
	var stage := int(result.stage)
	var stored := rival(coop)
	if stored.get("invited", false):
		if result.get("rematch", false):
			Save.erase(_key(coop))
			return Loc.t("%s took the rematch. The score is settled.") % stored.name
		if stage >= int(stored.stage) + WINDOW or stage >= Ladder.BOUTS.size():
			Save.erase(_key(coop))
			return Loc.t("%s has left the yard. Your paths never crossed again.") % stored.name
		return line_for(stored)
	# Passing through the gate without an answer means goodbye.
	var card: Dictionary = result.get("candidate", {})
	if not card.is_empty() and stage + 3 <= Ladder.BOUTS.size():
		Save.set_value(_key(coop), card)
		return line_for(card)
	if not stored.is_empty():
		Save.erase(_key(coop))
	return ""

static func line_for(card: Dictionary) -> String:
	if card.is_empty():
		return ""
	if not card.get("invited", false):
		return Loc.t("%s yielded. Invite a rematch at the trophy wall before your next fight.") % card.name
	return Loc.t("%s is in the physician’s care. Watch the gate from bout %d to %d.") % [card.name, int(card.stage) + 3, mini(Ladder.BOUTS.size(), int(card.stage) + WINDOW)]

static func nickname(counts: Dictionary) -> String:
	if int(counts.get("lifts", 0)) >= 2:
		return "Rescuer"
	if int(counts.get("blocks", 0)) >= 8:
		return "Wall of the arena"
	if int(counts.get("hunts", 0)) >= 2:
		return "Hunter"
	return "Survivor"

static func personal() -> Dictionary:
	return _read(PERSONAL)

# Account cosmetics survive a checkpoint rollback. The campaign still
# owns its count and the physical trophies on the wall.
static func seal_earned(bout: int) -> bool:
	if bout <= 0 or bout > Ladder.BOUTS.size() or bout % 4 != 0:
		return false
	if int(Save.get_value("victory_seals", 0)) & (1 << (bout / 4 - 1)):
		return true
	var state = Save.get_value(PERSONAL, {})
	return state is Dictionary and state.get("trophies") is Dictionary and state.trophies.has(str(bout))

# Old saves predate the permanent collection. Read all of the player's
# retained campaign profiles before a restart can replace their stories.
static func import_seals() -> void:
	var earned := {}
	var profiles := [Save.data]
	var coop = Save.data.get(Save.COOP_KEY)
	if coop is Dictionary:
		profiles.append_array(coop.values())
	for profile in profiles:
		if profile is Dictionary and profile.get(PERSONAL) is Dictionary:
			var awards = profile[PERSONAL].get("trophies")
			if awards is Dictionary:
				earned.merge(awards)
	_remember_seals(earned)

static func _remember_seals(trophies: Dictionary) -> void:
	var was := int(Save.get_value("victory_seals", 0))
	var mask := was
	for key in trophies:
		if not str(key).is_valid_int():
			continue
		var bout := int(key)
		if bout > 0 and bout <= Ladder.BOUTS.size() and bout % 4 == 0:
			mask |= 1 << (bout / 4 - 1)
	if mask != was:
		Save.set_value("victory_seals", mask)

static func boss_title(bout: int) -> String:
	var card := Ladder.bout(bout)
	return Ladder.foe_name(card.get("foes", []))

static func settle(result: Dictionary, lap: int, coop: bool, host: bool) -> void:
	if not result.get("won", false):
		return
	var stage := int(result.stage)
	var bout := int(result.get("bout", stage))
	var state := personal()
	var id := "%d/%d" % [lap, stage]
	if state.get("last") == id:
		return
	state.last = id
	var line := _settle_rival(result, coop) if host else ""
	var counts: Dictionary = state.get("counts", {})
	var chapter := "%d/%d" % [lap, (stage - 1) / 8]
	if counts.get("chapter") != chapter:
		counts = {"chapter": chapter}
	for k in ["lifts", "blocks"]:
		counts[k] = int(counts.get(k, 0)) + int(result.get("story", {}).get(k, 0))
	var trophies: Dictionary = state.get("trophies", {})
	var card := Ladder.bout(bout)
	if not card.is_empty() and card.foes[0].get("boss", false):
		var prize: Dictionary = trophies.get(str(bout), {})
		if int(prize.get("lap", 0)) < lap:
			trophies[str(bout)] = {"lap": lap, "count": int(prize.get("count", 0)) + 1}
			if card.foes[0].has("beast"):
				counts.hunts = int(counts.get("hunts", 0)) + 1
			if line == "":
				line = Loc.t("A trophy for defeating %s stands in the yard.") % boss_title(bout)
	if stage % 8 == 0:
		state.nickname = nickname(counts)
	state.counts = counts
	state.trophies = trophies
	_remember_seals(trophies)
	if line == "" and Body.treat_all_count(result.get("body", {})) > 0:
		line = Loc.t("The physician can tend your wounds.")
	var record := int(state.get("best", 0))
	var blocks := int(result.get("story", {}).get("blocks", 0))
	if blocks > record:
		state.best = blocks
		if line == "":
			line = Loc.t("A personal best of %d blocks in one fight!") % blocks
	result["yard_line"] = line
	Save.set_value(PERSONAL, state)

## Guest results may be delivered after a newer bout. Their personal awards
## are additive, while the visible chapter and nickname follow story order.
static func settle_guest(result: Dictionary, lap: int) -> void:
	if not result.get("won", false):
		return
	var stage := int(result.stage)
	var bout := int(result.get("bout", stage))
	var state := personal()
	var chapter := (lap - 1) * 8 + (stage - 1) / 8 + 1
	var victory := "%d/%d" % [lap, stage]
	var prior := str(state.get("last", "")).split("/")
	var prior_lap := prior[0].to_int() if prior.size() == 2 else 0
	var prior_stage := prior[1].to_int() if prior.size() == 2 else 0
	var active := (prior_lap - 1) * 8 + (prior_stage - 1) / 8 + 1 if prior_lap > 0 and prior_stage > 0 else 0
	var chapters: Dictionary = state.get("guest_chapters", {})
	if chapters.is_empty() and active > 0:
		var saved: Dictionary = state.get("counts", {}).duplicate()
		saved.seen = 1 << ((prior_stage - 1) % 8)
		saved.closed = prior_stage % 8 == 0
		chapters[str(active)] = saved
		if state.has("nickname"):
			state.guest_nickname_chapter = active
	var tally: Dictionary = chapters.get(str(chapter), {"chapter": "%d/%d" % [lap, (stage - 1) / 8]})
	var bit := 1 << ((stage - 1) % 8)
	var seen := int(tally.get("seen", 0))
	if seen & bit:
		return
	tally.seen = seen | bit
	var facts: Dictionary = result.get("story", {})
	for key in ["lifts", "blocks"]:
		tally[key] = int(tally.get(key, 0)) + int(facts.get(key, 0))
	var trophies: Dictionary = state.get("trophies", {})
	var card := Ladder.bout(bout)
	if not card.is_empty() and card.foes[0].get("boss", false):
		var prize: Dictionary = trophies.get(str(bout), {})
		var credited: Array = prize.get("guest_laps", [])
		# A legacy count cannot tell which laps were credited. Preserve it and
		# do not guess at wins at or before its last known lap.
		var through := int(prize.get("guest_through", prize.get("lap", 0)))
		if lap > through and not credited.any(func(earned): return int(earned) == lap):
			credited.append(lap)
			credited.sort()
			if credited.size() > 8:
				through = int(credited.pop_front())
			trophies[str(bout)] = {"lap": maxi(lap, int(prize.get("lap", 0))), "count": int(prize.get("count", 0)) + 1,
				"guest_through": through, "guest_laps": credited}
			if card.foes[0].has("beast"):
				tally.hunts = int(tally.get("hunts", 0)) + 1
			result["yard_line"] = Loc.t("A trophy for defeating %s stands in the yard.") % boss_title(bout)
	tally.closed = tally.get("closed", false) or stage % 8 == 0
	chapters[str(chapter)] = tally
	if chapter >= active:
		state.counts = tally.duplicate()
		state.counts.erase("seen")
		state.counts.erase("closed")
	if lap > prior_lap or (lap == prior_lap and stage > prior_stage):
		state.last = victory
	if tally.closed and chapter >= int(state.get("guest_nickname_chapter", 0)):
		state.nickname = nickname(tally)
		state.guest_nickname_chapter = chapter
	var oldest := maxi(chapter, active) - 15
	for key in chapters.keys():
		if str(key).to_int() < oldest:
			chapters.erase(key)
	state.best = maxi(int(state.get("best", 0)), int(facts.get("blocks", 0)))
	state.guest_chapters = chapters
	state.trophies = trophies
	_remember_seals(trophies)
	Save.set_value(PERSONAL, state)

static func costs(balance: int, stage: int, body: Dictionary, arms: Dictionary, wear: Dictionary, worn: Array) -> Dictionary:
	var b := Body.sanitize(body)
	var treatment := 0
	if Body.treat_all_count(b) >= 2:
		treatment = Body.treat_all_price(b, stage)
	elif not b.fractures.is_empty():
		var key: String = b.fractures.keys()[0]
		treatment = Body.set_price(key, int(b.fractures[key]), stage)
	elif not b.fresh.is_empty():
		treatment = Body.stitch_price(b)
	elif not b.stone.is_empty():
		treatment = Body.stone_price(stage)
	var a := Arms.sanitize(arms)
	var repairs := Arms.repair_cost(a, "R") + Arms.repair_cost(a, "L") + int(Armory.mend_all(wear, worn).cost)
	return {"balance": balance, "treat": treatment, "repair": repairs, "left": balance - treatment - repairs}
