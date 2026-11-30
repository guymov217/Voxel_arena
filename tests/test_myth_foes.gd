extends Node
## The foes of myth that came with the stone (Medusa, Talos, the Nemean Lion, the Phoenix): who they are in the data and the pools, how they look,
## and what each has that the others have not (Medusa's stare is tested with Gaze; Talos' nail in his heel is here).

var t

func _match(extra := {}):
	await get_tree().physics_frame
	await get_tree().physics_frame
	var m := Match.new()
	add_child(m)
	var opts := {"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 5, "loadout": {"main": "gladius", "off": ""}}
	opts.merge(extra, true)
	m.setup(opts)
	m.me.f.teleport(Vector3(0, 0, 0))
	return m

func _foe(m, key: String, at := Vector3(0, 0.1, 6.0)):
	var spec: Dictionary = m.enemy_spec({"e": key, "boss": true}, 0, 1)
	spec.pos = at
	spec.yaw = PI
	var e = m.spawn_fighter(spec)
	e.training = "still"   # (a dummy: it is only looked at)
	return e

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _blade(f: Fighter, part: VoxelPart, at: Vector3, J := 70.0) -> Dictionary:
	var dir := (part.global_position - at).normalized()
	return f.apply_hit(part, {"impulse": J, "type": "edge", "hardness": 0.9, "sharpness": 0.9, "point": at, "dir": dir, "axis": Vector3.RIGHT, "edge": Vector3.RIGHT, "heavy": 0.5})

# ---------- In the data and the pools ----------

func test_the_new_foes_are_in_the_data_and_the_pools() -> void:
	var en: Dictionary = Data.campaign.enemies
	t.check(en.has("medusa") and en.has("talos"), "Medusa and Talos are foes of the data")
	t.eq(String(en.medusa.mods.gaze), "medusa", "Medusa stares")
	t.check(float(en.talos.mods.bodyScale) >= 2.5 and String(en.talos.mods.plug) == "shinR", "Talos is a giant with a nail in his right heel")
	t.check(Data.beasts.has("nemean") and Data.beasts.has("phoenix"), "the Nemean Lion and the Phoenix are beasts")
	t.eq(String(Data.beasts.nemean["as"]), "lion", "the lion wears a lion's body")
	t.check(not Data.beasts.phoenix.has("as") and FineBody.beast_data("phoenix", "beastBody").has("cells"), "the Phoenix has a body of its own, and its own sculpt")
	t.check((Data.beasts.nemean.parts as Array).size() > 0 and (Data.beasts.phoenix.parts as Array).size() > 0, "with its voxels")
	var pool := Endless.pool()
	for k in ["medusa", "talos"]:
		t.check(not pool.men.has(k), "%s is not one of an ordinary wave's men" % k)
	for k in ["nemean", "phoenix"]:
		t.check(not pool.beasts.has(k), "%s is not one of an ordinary wave's beasts" % k)
	var great := Endless.great_foes().map(func(b): return String(b.get("e", b.get("beast", ""))))
	for k in ["medusa", "talos", "nemean", "phoenix"]:
		t.check(great.has(k), "%s comes as a great foe of the waves" % k)
	t.eq(great.size(), (Data.campaign.bosses as Array).size() + 4, "(the campaign's own come first, as they did, and four more after them)")
	t.eq(great.slice(great.size() - 4), ["medusa", "talos", "nemean", "phoenix"], "the myth's after")
	t.check(Edition.foe_open("foe:medusa") and Edition.foe_open("foe:talos") and Edition.foe_open("nemean") and Edition.foe_open("phoenix"), "and they can be met in the full game")
	for k in ["medusa", "talos", "nemean", "phoenix"]:
		t.check(Ladder.BOUTS.any(func(b): return b.foes.any(func(x): return String(x.get("e", x.get("beast", ""))) == k)), "%s has its day in the campaign's ladder" % k)

# ---------- Medusa ----------

func test_medusa_has_her_snakes_and_her_eyes_and_her_stare() -> void:
	var m = await _match()
	var spec: Dictionary = m.enemy_spec({"e": "medusa", "boss": true}, 0, 1)
	t.eq(String(spec.mods.get("look", "")), "medusa", "she has her look")
	t.eq(String(spec.mods.get("gaze", "")), "medusa", "and her stare")
	t.check(spec.loadout.armor.has("mon_snakes") and spec.loadout.armor.has("mon_snakes_b") and spec.loadout.armor.has("mon_snake_eyes"), "she wears snakes")
	var e = _foe(m, "medusa")
	t.eq(e.gaze, "medusa", "she is known for a starer")
	t.check(e.f.head.get_node_or_null("Armor_mon_snakes") != null, "the snakes are on her head")
	var lit := 0
	for i in e.f.head.fx.size():
		var c: Color = e.f.head.colors[i]
		if c.g > 0.95 and c.r > 0.8 and c.b < 0.35 and e.f.head.fy[i] >= 6 and e.f.head.fy[i] <= 7:
			lit += 1
	t.check(lit >= 4, "her eyes are lit (%d voxels)" % lit)
	t.check(e.f.skin.g > e.f.skin.r, "her skin has the green of what she is (%s)" % str(e.f.skin))
	m.queue_free()

# ---------- Talos ----------

func test_talos_is_a_giant_with_a_gold_nail_in_his_heel() -> void:
	var m = await _match()
	var e = _foe(m, "talos")
	var f: Fighter = e.f
	t.check(f.S > 2.5, "he is a giant (%.2f)" % f.S)
	var shin: VoxelPart = f.by_name.shinR
	var nail := MonsterLook.plug_cells(shin)
	t.check(nail.size() >= 20, "a nail of %d voxels in his right heel" % nail.size())
	var gold := 0
	var shown := 0
	for i in nail:
		var c: Color = shin.colors[i]
		if c.r > 0.9 and c.g > 0.7 and c.b < 0.4:
			gold += 1
		# (The new look draws a voxel painted before the body was built as skin: the nail is painted over what the body was built as, so it shows.)
		if shin.fine.has("base") and shin.fine.base.has(i) and shin.fine.base[i] != c:
			shown += 1
	t.eq(gold, nail.size(), "all of it gold")
	t.check(shin.fine.is_empty() or shown > 0, "and it is gold on the skin that is drawn (%d of its voxels differ from what the fine body was built as)" % shown)
	t.check(MonsterLook.plug_cells(f.by_name.shinL).size() > 0 and not f.plug_out, "(the other heel has the same cells, but his nail is only in the right one: the rule is mods.plug)")
	t.check(not f.plug_out, "it is in")
	var other_gold := 0
	for i in MonsterLook.plug_cells(f.by_name.shinL):
		var c2: Color = f.by_name.shinL.colors[i]
		if c2.r > 0.9 and c2.g > 0.7 and c2.b < 0.4:
			other_gold += 1
	t.eq(other_gold, 0, "no gold in the left heel")
	m.queue_free()

func test_a_blow_to_the_heel_takes_the_nail_and_what_it_held_pours() -> void:
	var m = await _match()
	var e = _foe(m, "talos")
	var f: Fighter = e.f
	await _steps(30)
	var shin: VoxelPart = f.by_name.shinR
	var nail := MonsterLook.plug_cells(shin)
	var at: Vector3 = shin.to_global(shin.local_of(nail[0]))
	var blood0 := f.blood
	var res := _blade(f, shin, at)
	t.check(res.get("plug", false), "the blow took the nail")
	t.check(f.plug_out, "and he knows it is out")
	t.eq(MonsterLook.plug_cells(shin).size(), 0, "none of it is left in his heel")
	await _steps(2)
	t.check(shin.artery >= Fighter.PLUG_ARTERY * 0.9, "a great vessel is open (%.1f)" % shin.artery)
	await _steps(480)   # (four seconds)
	var lost := blood0 - f.blood
	t.check(lost >= 6.0, "he is losing blood fast: %.1f in four seconds" % lost)
	t.check(f.alive, "(not yet dead, and the rest of him is whole)")
	# a second blow does not open it again (it is out once)
	var again := _blade(f, shin, at, 40.0)
	t.check(not again.get("plug", false), "the nail is out once")
	m.queue_free()

func test_a_blow_elsewhere_leaves_the_nail() -> void:
	var m = await _match()
	var e = _foe(m, "talos")
	var f: Fighter = e.f
	await _steps(30)
	var shin: VoxelPart = f.by_name.shinR
	var nail_n := MonsterLook.plug_cells(shin).size()
	var thigh: VoxelPart = f.by_name.thighR
	var res := _blade(f, thigh, thigh.global_position + Vector3(0, 0, 0.3))
	t.check(not res.get("plug", false) and not f.plug_out, "a blow to the thigh does nothing to it")
	var high: Vector3 = shin.to_global(Vector3(0, shin.half_ext.y * 0.8, 0))
	var res2 := _blade(f, shin, high, 30.0)
	t.check(not res2.get("plug", false), "nor one to the top of the shin")
	t.eq(MonsterLook.plug_cells(shin).size(), nail_n, "the nail is as it was")
	m.queue_free()

func test_another_man_has_no_nail() -> void:
	var m = await _match()
	var e = _foe(m, "titan")
	var f: Fighter = e.f
	await _steps(30)
	var shin: VoxelPart = f.by_name.shinR
	var nail := MonsterLook.plug_cells(shin)
	var at: Vector3 = shin.to_global(shin.local_of(nail[0]))
	var res := _blade(f, shin, at)
	t.check(not res.get("plug", false) and not f.plug_out, "the Titan's heel is a heel")
	m.queue_free()

# ---------- The Cyclops' eye ----------

func _eye_at(f: Fighter, fx: int, fy: int) -> Vector3:
	for i in f._eye_cells():
		if f.head.fx[i] == fx and f.head.fy[i] == fy:
			return f.head.to_global(f.head.local_of(i))
	return f.head.global_position

func _into_the_face(f: Fighter) -> Vector3:
	return -(f.head.global_transform.basis * Vector3(0, 0, 1)).normalized()

func _stab(f: Fighter, at: Vector3, type: String, J := 220.0) -> Dictionary:
	return f.apply_hit(f.head, {"impulse": J, "type": type, "hardness": 0.95, "sharpness": 0.95, "point": at, "dir": _into_the_face(f), "axis": Vector3.RIGHT, "edge": Vector3.RIGHT, "heavy": 0.5, "thrust": 1.0, "tpower": 1.0})

func test_a_point_into_the_cyclops_eye_goes_on_into_his_head_and_he_reels() -> void:
	var m = await _match()
	var e = _foe(m, "cyclops")
	var f: Fighter = e.f
	await _steps(30)
	var hp0 := f.head.hp
	var res := _stab(f, _eye_at(f, 4, 6), "point")
	t.check(res.get("eye_stab", false), "the point went through the eye")
	t.check(f.enraged, "and he is blind with rage")
	t.check(hp0 - f.head.hp >= 40.0, "it took a good part of his head: %.0f of %.0f" % [hp0 - f.head.hp, hp0])
	t.check(f.stagger >= 0.99 and f.daze_t >= 1.0, "he reels first (stagger %.2f, daze %.2f)" % [f.stagger, f.daze_t])
	t.check(f.alive, "(he is not dead of it)")
	m.queue_free()

func test_a_cut_across_the_eye_blinds_him_but_does_not_go_in() -> void:
	var m = await _match()
	var e = _foe(m, "cyclops")
	var f: Fighter = e.f
	await _steps(30)
	var res := _stab(f, _eye_at(f, 4, 6), "edge")
	t.check(not res.get("eye_stab", false), "no stab from a cut")
	t.check(f.enraged and f.daze_t >= 1.0, "but he is as blind and reeling")
	m.queue_free()

func test_a_point_elsewhere_in_his_face_is_not_the_weak_point() -> void:
	var m = await _match()
	var e = _foe(m, "cyclops")
	var f: Fighter = e.f
	await _steps(30)
	var res := _stab(f, _eye_at(f, 4, 1), "point", 60.0)   # (his chin)
	t.check(not res.get("eye_stab", false) and not f.enraged, "a point in the chin is only a point in the chin")
	m.queue_free()

func test_a_man_has_no_such_weak_point() -> void:
	var m = await _match()
	var spec: Dictionary = m.enemy_spec({"e": "recruit"}, 0, 1)
	spec.pos = Vector3(0, 0.1, 6.0)
	var e = m.spawn_fighter(spec)
	e.training = "still"
	var f: Fighter = e.f
	await _steps(30)
	var res := _stab(f, _eye_at(f, 4, 6), "point", 60.0)
	t.check(not res.get("eye_stab", false) and not f.enraged, "a man's eye is a man's eye (the giants only are enraged by it)")
	m.queue_free()

# ---------- The Phoenix and its ashes ----------

func _bird(m, at := Vector3(0, 0.1, 6.0)):
	var e = m.spawn_beast({"beast": "phoenix", "team": Match.ENEMY_TEAM, "pos": at, "yaw": PI})
	e.training = "still"
	return e

func _phoenixes(m) -> Array:
	return m.entities.filter(func(x): return x.kind == "beast" and String(x.f.species) == "phoenix" and x.f.alive)

func test_a_phoenix_that_dies_leaves_ashes_and_the_bout_waits_for_them() -> void:
	var m = await _match({"training": {"enemy": "none", "respawn": false}})
	var e = _bird(m)
	await _steps(30)
	e.f.die("test")
	await _steps(5)
	t.eq(m.ashes.heaps.size(), 1, "a heap is made where it fell")
	t.eq(m.coming, 1, "and a foe is on its way: the bout is not won")
	await _steps(Ashes.CRUMBLE_T * 120.0 + 20.0)
	t.check(not e.f.visible, "its body has crumbled to it")
	t.check(m.ashes.heaps[0].crumbled, "(and the heap is there)")
	m.queue_free()

func test_the_phoenix_rises_from_its_ashes_once_smaller_and_less_hardy() -> void:
	var m = await _match({"training": {"enemy": "none", "respawn": false}})
	var e = _bird(m)
	var s0: float = e.f.S
	var tough0: float = e.f.mods.get("toughness", 1.0)
	await _steps(30)
	e.f.die("test")
	await _steps(int(Ashes.WAIT * 120.0) + 60)
	var live := _phoenixes(m)
	t.eq(live.size(), 1, "it has risen")
	t.eq(m.ashes.heaps.size(), 0, "the heap is gone")
	t.eq(m.coming, 0, "and nothing is on its way")
	if live.size() == 1:
		var ne = live[0]
		t.check(ne.get("reborn", false) and ne != e, "a new one, born of the ashes")
		t.check(ne.f.S < s0 and ne.f.S > 0.7 * s0, "smaller (%.2f of %.2f)" % [ne.f.S, s0])
		t.check(float(ne.f.mods.toughness) < tough0, "and less hardy (%.2f of %.2f)" % [float(ne.f.mods.toughness), tough0])
		ne.f.die("test")
		await _steps(60)
		t.eq(m.ashes.heaps.size(), 0, "it is reborn once: no more ashes when it dies again")
		t.eq(m.coming, 0, "and the bout is free to end")
	m.queue_free()

func test_ashes_trodden_on_are_scattered_and_it_does_not_rise() -> void:
	var m = await _match({"training": {"enemy": "none", "respawn": false}})
	var e = _bird(m)
	await _steps(30)
	e.f.die("test")
	await _steps(int(Ashes.CRUMBLE_T * 120.0) + 30)
	var heap: Dictionary = m.ashes.heaps[0]
	var me = m.me
	me.f.teleport(Vector3(heap.p.x, 0, heap.p.z))
	await _steps(int(Ashes.TREAD_T * 120.0) + 40)
	t.eq(m.ashes.heaps.size(), 0, "a man standing in them scattered them")
	t.eq(m.coming, 0, "nothing is on its way")
	me.f.teleport(Vector3(0, 0, -4))
	await _steps(int(Ashes.WAIT * 120.0))
	t.eq(_phoenixes(m).size(), 0, "and it did not rise")
	m.queue_free()

func test_ashes_are_not_made_when_training_brings_the_enemy_back_by_itself() -> void:
	var m = await _match({"training": {"enemy": "none", "respawn": true}})
	var e = _bird(m)
	await _steps(30)
	e.f.die("test")
	await _steps(10)
	t.eq(m.ashes.heaps.size(), 0, "no heap (it comes back as Training brings every enemy back)")
	m.queue_free()

func test_a_beast_not_reborn_leaves_no_ashes() -> void:
	var m = await _match({"training": {"enemy": "none", "respawn": false}})
	var e = m.spawn_beast({"beast": "griffin", "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 6.0), "yaw": PI})
	e.training = "still"
	await _steps(30)
	e.f.die("test")
	await _steps(10)
	t.eq(m.ashes.heaps.size(), 0, "the griffin's body is a body")
	t.eq(m.coming, 0, "")
	m.queue_free()

func test_a_guest_draws_the_heap_the_host_tells_of_and_clears_it() -> void:
	var m = await _match({"training": {"enemy": "none", "respawn": false}})
	var e = _bird(m)
	m.role = "guest"
	m.guest_message("ash", {"k": "heap", "id": e.id, "p": [1.0, 0.05, 2.0]})
	t.check(m.ashes.heaps.any(func(h): return int(h.id) == e.id), "the heap is kept by its id")
	t.check(not e.f.visible, "and the body that was there is hidden")
	for junk in ["x", 5, null, [], {"k": "heap"}, {"k": "boom", "id": e.id, "p": [0, 0, 0]}, {"k": "heap", "id": e.id, "p": [1e9, 0, 0]}, {"k": "heap", "id": e.id, "p": "x"}]:
		m.guest_message("ash", junk)
	t.eq(m.ashes.heaps.size(), 1, "what is no heap is not made one")
	m.guest_message("ash", {"k": "rise", "id": e.id, "p": [1.0, 0.05, 2.0]})
	t.eq(m.ashes.heaps.size(), 0, "and it is cleared when the host says it rose")
	m.queue_free()

# ---------- The Nemean Lion ----------

func _removed(res: Dictionary) -> int:
	var n := 0
	for r in res.get("removed", []):
		n += (r.indices as Array).size()
	return n

func _cut(f, part: VoxelPart, J := 70.0, type := "edge") -> Dictionary:
	var at: Vector3 = part.global_position + Vector3(0, part.half_ext.y * 0.5, 0)
	return f.apply_hit(part, {"impulse": J, "type": type, "hardness": 0.9, "sharpness": 0.9 if type != "blunt" else 0.0, "point": at, "dir": Vector3.DOWN, "axis": Vector3.RIGHT, "edge": Vector3.RIGHT, "heavy": 0.5})

func test_the_nemean_lions_hide_turns_a_blade_a_club_less_and_its_mouth_not_at_all() -> void:
	var m = await _match({"training": {"enemy": "none", "respawn": false}})
	var lion = m.spawn_beast({"beast": "lion", "team": Match.ENEMY_TEAM, "pos": Vector3(-4, 0.1, 6.0), "yaw": PI, "scale": 1.6})
	var nem = m.spawn_beast({"beast": "nemean", "team": Match.ENEMY_TEAM, "pos": Vector3(4, 0.1, 6.0), "yaw": PI, "scale": 1.6})
	lion.training = "still"
	nem.training = "still"
	await _steps(40)
	var rl := _cut(lion.f, lion.f.torso)
	var rn := _cut(nem.f, nem.f.torso)
	t.check(_removed(rl) > 0, "a blade takes flesh off an ordinary lion (%d)" % _removed(rl))
	t.check(rn.get("hide", false), "and meets the Nemean's hide")
	t.check(_removed(rn) < 0.5 * _removed(rl), "which lets in little of it: %d against %d" % [_removed(rn), _removed(rl)])
	var rm := _cut(nem.f, nem.f.head)
	t.check(not rm.get("hide", false), "its mouth has none: a blade there is a blade")
	var bl := _cut(lion.f, lion.f.torso, 70.0, "blunt")
	var bn := _cut(nem.f, nem.f.torso, 70.0, "blunt")
	t.check(float(bn.get("dmg", 0.0)) < float(bl.get("dmg", 0.0)), "a club does less to it than to a lion: %.1f against %.1f" % [float(bn.get("dmg", 0.0)), float(bl.get("dmg", 0.0))])
	t.check(nem.f.alive and lion.f.alive, "(neither is dead of it)")
	m.queue_free()

func test_the_nemean_lion_and_the_phoenix_are_drawn_tinted_and_called_by_their_bodys_voice() -> void:
	t.eq(Voices.beast_call("nemean"), "roar", "the Nemean Lion roars")
	t.eq(Voices.beast_call("phoenix"), "screech", "the Phoenix screeches")
	var m = await _match({"training": {"enemy": "none", "respawn": false}})
	var nem = m.spawn_beast({"beast": "nemean", "team": Match.ENEMY_TEAM, "pos": Vector3(4, 0.1, 6.0), "yaw": PI})
	t.eq(Voices.file_key(nem.f, "call"), "lion_call", "it has a lion's rendered voice")
	var ph = m.spawn_beast({"beast": "phoenix", "team": Match.ENEMY_TEAM, "pos": Vector3(-4, 0.1, 6.0), "yaw": PI})
	t.eq(Voices.file_key(ph.f, "hurt"), "phoenix_hurt", "and the Phoenix, a bird of fire, a voice of its own (not the griffin's)")
	t.check(nem.f.display_name.contains("Nemean") and ph.f.display_name.contains("Phoenix"), "and their own names (%s, %s)" % [nem.f.display_name, ph.f.display_name])
	m.queue_free()

# ---------- Drawn in the new look ----------

## Talos and Medusa are drawn as the other men of the arena are (the fine body, the fine head), not as the blocks of the classic look.
func test_talos_and_medusa_are_drawn_in_the_new_look_and_not_in_blocks() -> void:
	var m = await _match()
	var ta = _foe(m, "talos", Vector3(-3, 0.1, 6.0))
	var med = _foe(m, "medusa", Vector3(3, 0.1, 6.0))
	await _steps(30)
	var f: Fighter = ta.f
	t.eq(Physique.giant_of(f), "talos", "Talos is a giant of the new look")
	t.eq(Physique.build_of(f), "titan", "on the Titan's body")
	t.check(Physique.applies(f, "human"), "drawn by the new look")
	t.eq(String(f.head.fine.get("giant", "")), "talos", "with a head of his own (data/fine_head_talos.json)")
	var blocks := []
	for p in f.parts:
		if p.fine.is_empty():
			blocks.append(String(p.part_name))
	t.check(blocks.is_empty(), "every part of him is drawn fine (in blocks: %s)" % str(blocks))
	t.eq(String(f.by_name.torso.fine.get("build", "")), "titan", "his trunk is the fine body of the build")
	var g: Fighter = med.f
	t.check(Physique.applies(g, "human") and Physique.giant_of(g) == "", "Medusa is drawn as a man is")
	t.eq(Physique.build_of(g), "champion", "lean, a duelist")
	var blocks2 := []
	for p in g.parts:
		if p.fine.is_empty():
			blocks2.append(String(p.part_name))
	t.check(blocks2.is_empty(), "every part of her is drawn fine (in blocks: %s)" % str(blocks2))
	t.eq(Physique.head_of(g), "medusa", "with a head of her own, the snakes of her hair sculpted into it (data/fine_head_medusa.json)")
	t.eq(String(g.head.fine.get("giant", "")), "medusa", "and it is what is drawn")
	t.check(g.head.get_node_or_null("Armor_mon_snakes") != null and g.head.get_node_or_null("Armor_mon_snakes").get_child_count() >= 0, "(the snakes of the classic look are there for him: the cells of the part)")
	m.queue_free()

# ---------- In every mode ----------

## The campaign: the four boss days they took (the troll's, the gorilla's, the chimera's, the mammoth's), each foe alone, as a boss comes.
func test_the_campaign_brings_each_of_them_on_a_boss_day_alone() -> void:
	var days := {28: "talos", 36: "nemean", 44: "phoenix", 48: "medusa"}
	for n in days:
		var st := Data.stage(int(n), 1)
		t.check(bool(st.boss), "bout %d is a boss's day" % n)
		var first: Array = st.rounds[0]
		t.eq(first.size(), 1, "one foe comes through the gate at bout %d" % n)
		t.eq(String(first[0].get("e", first[0].get("beast", ""))), String(days[n]), "bout %d is %s's" % [n, days[n]])
		t.check(bool(first[0].get("boss", false)), "and he is a boss")
		t.check(st.late.is_empty(), "no second wave")
		var party := Data.stage(int(n), 4, 0, false)
		t.eq(party.rounds[0].size(), 1, "and alone for a party of four")
		t.check(float(party.rounds[0][0].get("party_hp", 1.0)) > 1.0, "the tougher for each friend")
	var names := {28: "Talos", 36: "The Nemean Lion", 44: "The Phoenix", 48: "Medusa"}
	for n in names:
		t.eq(String(Data.stage(int(n), 1).title), Loc.t(String(names[n])), "the board names bout %d for him" % n)
	# They took the place of the troll, the gorilla, the chimera and the mammoth, nobody else's: sixteen bosses, no two alike.
	var bosses := []
	for b in Ladder.BOUTS:
		if b.foes.any(func(x): return bool(x.get("boss", false))):
			bosses.append(String(b.foes[0].get("e", b.foes[0].get("beast", ""))))
	t.eq(bosses.size(), 16, "sixteen boss days")
	var seen := {}
	for k in bosses:
		t.check(not seen.has(k), "%s comes once" % k)
		seen[k] = true

## Every one of them is built for the campaign as the stage's own foe, at the stage they stand: the beasts as beasts (a boss), the men as men,
## Medusa without a helmet over her snakes whatever the stage's gear and the steel of a returning boss say, her blade coated with venom late on.
func test_each_of_them_is_built_for_his_boss_day() -> void:
	var m = await _match()
	m.mode = "campaign"   # (only the spec is asked for, as the stage's gear and a returning boss's steel make it)
	for n in [28, 36, 44, 48]:
		m.stage = n
		var en: Dictionary = Data.stage(n, 1).rounds[0][0]
		var spec: Dictionary = m.enemy_spec(en, 0, 1)
		if en.has("beast"):
			t.eq(String(spec.kind), "beast", "bout %d: a beast" % n)
			t.eq(String(spec.beast), String(en.beast), "bout %d: %s" % [n, en.beast])
			t.check(bool(spec.boss), "bout %d: a boss" % n)
		else:
			t.eq(String(spec.kind), "bot", "bout %d: a man" % n)
			t.check(bool(spec.boss), "bout %d: a boss" % n)
			t.eq(String(spec.mods.get("look", "")), String(en.e), "bout %d: he has his look" % n)
			if String(en.e) == "medusa":
				var helmets: Array = (spec.loadout.armor as Array).filter(func(x): return MonsterLook.HELMS.has(String(x)))
				t.check(helmets.is_empty(), "Medusa wears no helm: %s" % str(spec.loadout.armor))
				t.check((spec.loadout.armor as Array).has("mon_snakes"), "her snakes are her crown")
				t.check((spec.loadout.armor as Array).has("steelLorica") and (spec.loadout.armor as Array).has("steelGreaves"), "she is in steel past the 36th bout")
				t.eq(String(spec.loadout.main.get("imbue", "")), "venom", "her blade coated with venom")
			else:
				t.eq(String(spec.mods.get("plug", "")), "shinR", "Talos has his nail")
	m.queue_free()

## The gate (GateChoice, the gate's cards): a boss's day is one big card with the boss on it alone, for a party of any size and the tougher for each friend, built as the fight
## brings him (Match.bout_foes); and the two bosses of a stretch come by the run's draw, about half and half, each stretch giving a run both of them (never a stretch's boss twice).
func test_the_gates_card_shows_each_of_them_alone_and_the_draw_gives_a_stretch_both_its_bosses() -> void:
	var days := {28: "talos", 36: "nemean", 44: "phoenix", 48: "medusa"}
	for n in days:
		var tough_alone := 0.0
		for pl in [1, 2, 4]:
			var specs: Array = Match.bout_foes(int(n), pl, int(n), false)
			t.eq(specs.size(), 1, "bout %d, %d players: one foe on the card" % [n, pl])
			if specs.is_empty():
				continue
			var sp: Dictionary = specs[0].spec
			t.check(bool(sp.get("boss", false)) and not bool(specs[0].get("late", false)), "bout %d, %d players: a boss, in the first wave" % [n, pl])
			var kind: String = String(sp.get("beast", "")) if String(sp.kind) == "beast" else String(sp.mods.get("look", ""))
			t.eq(kind, String(days[n]), "bout %d, %d players: he is %s" % [n, pl, days[n]])
			var tough: float = float(sp.get("hp_k", 1.0)) * float(sp.get("mods", {}).get("toughness", 1.0))
			if pl == 1:
				tough_alone = tough
			else:
				t.check(tough > tough_alone, "bout %d: the tougher for %d players (%.2f against %.2f)" % [n, pl, tough, tough_alone])
	for pair in [[28, 32], [36, 40], [44, 48]]:
		var got := {}
		for run_seed in range(1, 201):
			var o: Array = GateChoice.offers(int(pair[0]), run_seed, [])
			var other: Array = GateChoice.offers(int(pair[1]), run_seed, [])
			t.eq(o.size(), 1, "a boss's day is no choice")
			got[int(o[0].bout)] = int(got.get(int(o[0].bout), 0)) + 1
			t.check(int(o[0].bout) != int(other[0].bout), "run %d: the stretch's two days bring two different bosses (%d, %d)" % [run_seed, int(o[0].bout), int(other[0].bout)])
			if int(o[0].bout) == int(other[0].bout):
				break
		t.eq(got.keys().size(), 2, "stretch %d to %d: runs get either boss first" % [pair[0] - 3, pair[1]])
		for b in got:
			t.check(int(got[b]) > 60 and int(got[b]) < 140, "boss %d comes first in about half the runs (%d of 200)" % [b, int(got[b])])

## The circus: each has a boss's bout, among the others of a day (the days are seven still), with a line of its own for the board.
func test_the_circus_has_each_of_them_in_a_day_of_its_own() -> void:
	t.eq(Circus.days().size(), 7, "seven days")
	var want := {"medusa": 2, "phoenix": 3, "nemean": 4, "talos": 5}
	for k in want:
		var found := []
		for di in Circus.days().size():
			for b in Circus.days()[di].bouts:
				for en in b.enemies:
					if String(en.get("e", en.get("beast", ""))) == String(k) and bool(en.get("boss", false)):
						found.append(di)
						t.check(bool(b.get("boss", false)) and String(b.get("intro", "")) != "", "%s's bout is a boss's, with its line" % k)
		t.eq(found, [int(want[k])], "%s comes on day %d" % [k, int(want[k]) + 1])
	var m = await _match()
	for di in [2, 3, 4, 5]:
		for b in Circus.days()[di].bouts:
			for en in b.enemies:
				var spec: Dictionary = m.enemy_spec(en, 0, 1)
				t.check(String(spec.kind) == ("beast" if en.has("beast") else "bot"), "a bout of day %d builds (%s)" % [di + 1, b.name])
	m.queue_free()

## The hunt: the Phoenix's wave and the Nemean Lion's are in the table (they took the chimera's and the mammoth's), and the waves past it may draw them.
func test_the_hunt_has_the_phoenix_and_the_nemean_lion() -> void:
	var table: Array = Data.modes.huntWaves
	var boss_beasts := []
	for w in table:
		for g in w:
			if bool(g.get("boss", false)):
				boss_beasts.append(String(g.beast))
	for k in ["phoenix", "nemean"]:
		t.check(boss_beasts.has(k), "%s has a wave of the hunt" % k)
	var m = await _match({"mode": "hunt"})
	var drawn := {}
	for n in range(table.size() + 1, table.size() + 80):
		for g in m.modes.hunt_wave(n):
			drawn[String(g.beast)] = true
	t.check(drawn.has("phoenix") and drawn.has("nemean"), "and the waves after the table draw them too")
	m.queue_free()

## A beast that wears another's body (the Nemean Lion a lion's) does what that body's kind does: it swipes with its claws. The Phoenix has a body of its own: a bird on two legs does not swipe, and its fury comes with its wounds.
func test_a_beast_in_anothers_body_does_what_that_kind_does() -> void:
	var m = await _match()
	var nem = m.spawn_beast({"beast": "nemean", "team": Match.ENEMY_TEAM, "pos": Vector3(4, 0.1, 6.0), "yaw": PI})
	var ph = m.spawn_beast({"beast": "phoenix", "team": Match.ENEMY_TEAM, "pos": Vector3(-4, 0.1, 6.0), "yaw": PI})
	var lion = m.spawn_beast({"beast": "lion", "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 9.0), "yaw": PI})
	t.eq(String(nem.f.kin), "lion", "the Nemean Lion's body is a lion's")
	t.eq(String(ph.f.kin), "phoenix", "the Phoenix's is its own")
	t.eq(String(lion.f.kin), "lion", "a lion's is its own")
	t.check(Beast.SWIPERS.has(nem.f.kin) and not Beast.SWIPERS.has(ph.f.kin), "the Nemean Lion swipes with its claws, the Phoenix (two legs to stand on) does not")
	t.check(Beast.FURIES.has(ph.f.kin) and not Beast.FURIES.has(nem.f.kin), "the Phoenix grows wild as it is hurt, as the griffin does, the Nemean Lion as a lion does not")
	t.eq(ph.f.legs.size(), 2, "it stands on two legs")
	t.eq(ph.f.wings.size(), 2, "with two wings")
	m.queue_free()

## The boss days run as they are (the real pipeline: the gate, the stage's gear, the entrance, the fight): each foe comes in the arena, alone, as the boss of its day,
## and the bout goes on a while with the man's autopilot against it, nothing thrown. (A script error does not fail a test: the runner's output is read for them.)
func test_the_boss_days_come_in_and_the_fight_goes_on() -> void:
	var days := {28: "talos", 36: "nemean", 44: "phoenix", 48: "medusa"}
	for n in days:
		var m := Match.new()
		add_child(m)
		m.setup({"mode": "campaign", "stage": int(n), "headless": true, "autopilot": true, "loadout": {"main": "gladius", "off": "roundShield"}, "seed": 5})
		var foes: Array = m.enemies()
		t.eq(foes.size(), 1, "bout %d: one foe in the arena" % n)
		if foes.is_empty():
			m.queue_free()
			continue
		var f = foes[0].f
		var kind: String = f.species if f is Beast else String(f.mods.get("look", ""))
		t.eq(kind, String(days[n]), "bout %d: %s" % [n, days[n]])
		for i in 360:
			await get_tree().physics_frame
		t.check(is_instance_valid(f) and m.entities.size() >= 2, "bout %d: the fight goes on (%d in the arena)" % [n, m.entities.size()])
		m.queue_free()
		await get_tree().process_frame

# ---------- Effects ----------

## What a blow on the new foes sounds like, and what the guests are told of it (the "fx" message's flags).
func test_the_new_foes_blows_ring_and_the_guests_are_told_of_them() -> void:
	var m = await _match()
	var ta = _foe(m, "talos")
	var human = _man_dummy(m)
	var plain := {"J": 30.0, "type": "edge", "res": {}, "char": human.f}
	var hide := {"J": 30.0, "type": "edge", "res": {"hide": true}, "char": human.f}
	var on_talos := {"J": 30.0, "type": "edge", "res": {}, "char": ta.f}
	var nail := {"J": 30.0, "type": "edge", "res": {"plug": true}, "char": ta.f}
	var names := func(h: Dictionary) -> Array: return Match.hit_sounds(h).map(func(x): return x[0])
	t.check(not names.call(plain).has("clang"), "a blade on a man does not ring")
	t.check(names.call(hide).has("clang"), "a blade the Nemean Lion's hide turned does")
	t.check(names.call(on_talos).has("clang"), "a blade on bronze Talos does")
	t.check(names.call(nail).has("clang"), "and the nail going from his heel")
	var loud: float = 0.0
	for x in Match.hit_sounds(nail):
		if x[0] == "clang":
			loud = maxf(loud, float(x[1]))
	t.check(loud >= 0.99, "(the nail's ring the loudest: %.2f)" % loud)
	t.check(Match.is_bronze(ta.f) and not Match.is_bronze(human.f), "only Talos is bronze")
	t.eq(Match.hit_flags({"stone": true}), ["st"], "stone struck: told")
	t.eq(Match.hit_flags({"hide": true}), ["hd"], "a blade turned by the hide: told")
	t.eq(Match.hit_flags({"plug": true}), ["pl"], "the nail out: told")
	t.eq(Match.hit_flags({}), [], "an ordinary blow: nothing more")
	m.queue_free()

func _man_dummy(m):
	var e = m.spawn_fighter({"kind": "npc", "name": "Dummy", "loadout": {"main": "gladius", "off": ""}, "team": Match.ENEMY_TEAM, "pos": Vector3(-5, 0.1, 6.0), "yaw": PI})
	e.training = "still"
	return e

## A guest told of a turned blade or a nail pulled draws it (nothing to see in a headless run, and nothing to go wrong in it).
func test_a_guest_takes_the_new_hit_flags_without_trouble() -> void:
	var m = await _match()
	m.role = "guest"
	for flags in [{"hd": true}, {"pl": true}, {"st": true}, {"hd": true, "pl": true, "o": 40}]:
		var msg := {"k": "hit", "p": [1.0, 1.0, 1.0], "d": [0.0, 0.0, 1.0], "J": 24.0, "t": "edge"}
		msg.merge(flags, true)
		m.guest_message("fx", msg)
	t.check(true, "(taken)")
	m.queue_free()

## The Phoenix's ash: how near it is to rising, from nothing at the crumble to all of it when it rises.
func test_the_ash_heats_as_its_time_comes() -> void:
	t.eq(Ashes.readiness(0.0), 0.0, "before it crumbles: not at all")
	t.eq(Ashes.readiness(Ashes.CRUMBLE_T), 0.0, "as it crumbles: not at all")
	t.eq(Ashes.readiness(Ashes.WAIT), 1.0, "when it rises: wholly")
	t.check(Ashes.readiness(Ashes.WAIT * 0.5) > 0.0 and Ashes.readiness(Ashes.WAIT * 0.5) < Ashes.readiness(Ashes.WAIT * 0.8), "and it grows between")
	t.check(Ashes.WAIT - Ashes.FLARE_BEFORE > Ashes.CRUMBLE_T, "(the flare comes after the crumble)")


## What is drawn of a body: the average of the colours of its outside as the new look has them (the fine voxels' own).
func _drawn(p: VoxelPart) -> Color:
	var own: PackedColorArray = p.fine.get("own", PackedColorArray())
	var par: PackedInt32Array = p.fine.get("par", PackedInt32Array())
	var r := 0.0
	var g := 0.0
	var b := 0.0
	var n := 0
	for s in own.size():
		var j := par[s]
		if j >= 0 and not FineBody.UNTINTED_KINDS.has(int(p.kinds[j])):
			r += own[s].r
			g += own[s].g
			b += own[s].b
			n += 1
	return Color(r / maxf(1.0, n), g / maxf(1.0, n), b / maxf(1.0, n))

## The Phoenix is flame (its own sculpt) and the Nemean Lion is gold (a tint) as they are DRAWN: the sculpt of the body the Nemean Lion wears paints cells of its own, and a
## tint laid only on the voxels under them showed on none.
func test_the_phoenix_and_the_nemean_lion_are_drawn_in_their_own_colours() -> void:
	var m = await _match()
	var out := {}
	for k in ["griffin", "phoenix", "lion", "nemean"]:
		var e = m.spawn_beast({"beast": k, "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 6.0), "yaw": PI})
		out[k] = [_drawn(e.f.torso), _drawn(e.f.head)]
	for i in 2:
		var gr: Color = out.griffin[i]
		var ph: Color = out.phoenix[i]
		t.check(gr.g / gr.r > 0.75 and ph.g / ph.r < 0.7 and ph.b / ph.r < 0.3 and ph.g / ph.r < gr.g / gr.r - 0.2, "the Phoenix is flame, red and orange and gold, where the griffin is cream (%s: %.2f vs %.2f of green to red, %.2f of blue)" % [["body", "head"][i], ph.g / ph.r, gr.g / gr.r, ph.b / ph.r])
		var li: Color = out.lion[i]
		var ne: Color = out.nemean[i]
		t.check(ne.b / ne.r < li.b / li.r * 0.85 and ne.r > li.r, "the Nemean Lion is a deeper gold than the lion (%s: blue to red %.2f vs %.2f)" % [["body", "head"][i], ne.b / ne.r, li.b / li.r])
	m.queue_free()

## The Phoenix is a bird of fire with a body of its own (tools/gen_phoenix.py, its sculpt in tools/beast_sculpts.py): two legs to stand on, a neck, a crested head, two
## great wings and a tail that trails in streamers; each part sculpted, each joint inside the part it joins.
func test_the_phoenix_is_a_firebird_with_a_body_of_its_own() -> void:
	var def: Dictionary = Data.beasts.phoenix
	var by := {}
	for p in def.parts:
		by[String(p.name)] = p
	for n in ["beastBody", "neck", "beastHead", "legFL", "legFLLo", "legFR", "legFRLo", "wingL", "wingR", "tail", "tail2"]:
		t.check(by.has(n), "it has a " + n)
		var d := FineBody.beast_data("phoenix", n)
		t.check(d.has("cells") and (d.cells as PackedInt32Array).size() > 0, "and %s is sculpted" % n)
	t.check(bool(def.flies) and String(def.breath) == "fire" and bool(def.rebirth), "it flies, breathes fire and is reborn")
	t.check(not def.has("voice") and not def.has("as"), "with a voice of its own (phoenix_call, not the griffin's)")
	t.check(not by.has("legBL") and not by.has("legBR"), "it has no hind legs: it is a bird")
	# (A joint is where two parts meet: it lies within the part it hangs from, and within its own.)
	for n in by:
		var p: Dictionary = by[n]
		if p.get("parent") == null:
			continue
		var par: Dictionary = by[String(p.parent)]
		var s := float(p.scale)
		var q := Quaternion(float(p.rot[0]), float(p.rot[1]), float(p.rot[2]), float(p.rot[3]))
		var j: Vector3 = Vector3(float(p.pos[0]), float(p.pos[1]), float(p.pos[2])) + q * (Vector3(float(p.ca[0]), float(p.ca[1]), float(p.ca[2])) * s)
		var pq := Quaternion(float(par.rot[0]), float(par.rot[1]), float(par.rot[2]), float(par.rot[3]))
		var jp: Vector3 = pq.inverse() * (j - Vector3(float(par.pos[0]), float(par.pos[1]), float(par.pos[2])))
		var half := Vector3(float(par.grid[0]), float(par.grid[1]), float(par.grid[2])) * 0.0275 * float(par.scale) * 0.5
		t.check(absf(jp.x) <= half.x + 0.05 and absf(jp.y) <= half.y + 0.05 and absf(jp.z) <= half.z + 0.05, "%s hangs from a joint inside the %s (%s of %s)" % [n, String(p.parent), jp.snapped(Vector3(0.01, 0.01, 0.01)), half.snapped(Vector3(0.01, 0.01, 0.01))])
		var pa := Vector3(float(p.pa[0]), float(p.pa[1]), float(p.pa[2])) * float(par.scale)
		t.check(absf(pa.x - jp.x) < 0.01 and absf(pa.y - jp.y) < 0.01 and absf(pa.z - jp.z) < 0.01, "and the parent's anchor is the same place (%s)" % n)

## It stands on its two legs, whole, and lives.
func test_the_firebird_stands_on_two_legs() -> void:
	var m = await _match()
	var e = m.spawn_beast({"beast": "phoenix", "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 6.0), "yaw": PI})
	e.training = "still"
	var f: Beast = e.f
	t.eq(f.legs.size(), 2, "two legs")
	t.eq(f.wings.size(), 2, "two wings")
	await _steps(240)
	t.check(f.alive and f.torso.global_position.y > 1.2 and f.head.global_position.y > f.torso.global_position.y + 0.8, "it stands, its head up on its neck (body %.2f m, head %.2f m)" % [f.torso.global_position.y, f.head.global_position.y])
	t.check(f.parts.all(func(p): return p.joint != null or p == f.torso), "every part still hangs on its joint")
	m.queue_free()

## It is flame, not flesh: what comes out of a wound is embers (a blow's spray, a cut artery's jet, a stump's stream, a wound's drip), the sand takes no mark of blood, and in dying it leaves no pool.
func test_the_phoenix_bleeds_embers_and_not_blood() -> void:
	var m = await _match()
	var bird = _bird(m)
	var lion = m.spawn_beast({"beast": "lion", "team": Match.ENEMY_TEAM, "pos": Vector3(4, 0.1, 6.0), "yaw": PI})
	lion.training = "still"
	await _steps(10)
	t.check(Match.bleeds_fire(bird.f) and not Match.bleeds_fire(lion.f) and not Match.bleeds_fire(m.me.f), "the Phoenix's wounds are of fire; the lion's and a man's are not")
	t.check(bird.f.parts.all(func(p): return p.spurt_kind == "firespurt") and lion.f.parts.all(func(p): return p.spurt_kind == "spurt"), "every part of it pours embers, the lion's parts blood")
	t.check(bool(Data.beasts.phoenix.get("bloodless", false)) and not bool(Data.beasts.lion.get("bloodless", false)), "and its death leaves no pool of blood")
	for k in VoxelPart.POURS:
		for kind in VoxelPart.POURS[k]:
			t.check(Fx.KINDS.has(kind), "what a '%s' wound pours is a particle that exists (%s)" % [k, kind])
	m.queue_free()
