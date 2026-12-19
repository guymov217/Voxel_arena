extends Node
## The campaign body (Body): what a fight leaves on a gladiator is read off him, kept, and built
## back into him; the physician fits prosthetics; the rare medicine heals a scar; an elephant's
## stomp crushes the part it lands on.

var t

func _match() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3})
	return m

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func test_wounds_are_read_off_and_kept() -> void:
	var m := _match()
	var f: Fighter = m.me.f
	await _steps(30)
	var th: VoxelPart = f.by_name.thighR
	var hole := []
	for i in th.fx.size():
		if th.fx[i] < 2 and th.fy[i] > 6 and th.fy[i] < 10:
			hole.append(i)
	th.remove_voxels(hole)
	f.detach_limb(f.by_name.forearmL, {"removed": [], "severed": []})
	f.head.remove_voxels(Body.eye_voxels(f.head, "R"))
	var r := Body.merge(Body.empty(), Body.snapshot(f))
	t.check(r.body.missing.has("forearmL"), "the lost forearm is kept")
	t.check(r.body.scars.has("thighR") and r.body.scars.thighR.size() == hole.size(), "the hole in the thigh is kept as a scar (%d voxels)" % hole.size())
	t.eq(r.body.eyes.get("R", ""), "lost", "the right eye is lost")
	t.check(r.doctor, "a lost hand and eye take him to the physician")
	t.check(Body.summary(r.body).contains("no left forearm") or Body.summary(r.body).contains("forearm"), "the summary says so: " + Body.summary(r.body))
	# Built again from that body: the dent, the stump, the dark eye.
	var e2 = m.spawn_fighter({"kind": "bot", "name": "B", "loadout": {"main": "gladius", "off": "roundShield"}, "team": 0, "pos": Vector3(3, 0, 0), "yaw": 0.0, "body": r.body})
	e2.erase("bot")
	e2.drive = func(_e): return {}
	var g: Fighter = e2.f
	await _steps(30)
	var th2: VoxelPart = g.by_name.thighR
	t.eq(th2.fx.size() - th2.alive_count, hole.size(), "the old wound is a dent of the same voxels")
	t.check(g.by_name.forearmL.missing and not g.by_name.forearmL.visible and g.weapons.L == null, "no left forearm, so no shield")
	t.check(g.eye_floor > 0.2, "one eye: the aim never quite steadies")
	m.queue_free()

## How well a part still works (VoxelPart.function) is kept between the writes of what it reads: asked, it is what working it out afresh gives, after
## every kind of thing that changes it, and through a frost that thaws by the clock.
func test_a_parts_function_is_the_same_kept_or_worked_out() -> void:
	var m := _match()
	var f: Fighter = m.me.f
	await _steps(20)
	var th: VoxelPart = f.by_name.thighR
	var off := []
	var same := func(what: String) -> void:
		var a := th.function()
		var b := th.function()   # (the second answer is the kept one)
		if a != th._function_now() or b != a:
			off.append("%s: asked %s and %s, worked out %s" % [what, a, b, th._function_now()])
	same.call("whole")
	t.check(th._fn_at == th._fn_ver, "an answer is kept once asked")
	th.hp = 62.0
	t.check(th._fn_at != th._fn_ver, "and let go at a write of what it reads")
	same.call("hurt")
	th.remove_voxels([0, 1, 2, 3, 4, 5, 6, 7])
	same.call("eight voxels gone")
	th.fracture = 1
	same.call("cracked")
	th.fracture = 2
	th.fractured = true
	same.call("broken through")
	th.fractured = false
	th.fracture = 0
	th.hanging = true
	same.call("hanging")
	th.hanging = false
	th.prosthetic = "peg"
	th.pro_full = th.alive_count
	same.call("a peg")
	th.pro_level = 2
	same.call("a peg the smith has worked on")
	th.remove_voxels([8, 9, 10, 11])
	same.call("the peg chipped")
	th.prosthetic = ""
	th.pro_full = 0
	th.pro_level = 0
	# A frost on it: a fifth of what it was until the clock passes, asked afresh all the while, and whole again after.
	var warm := th.function()
	th.frozen_until = VoxelPart.clock() + 0.05
	same.call("frozen")
	t.check(is_equal_approx(th.function(), warm * 0.2), "frozen it hardly moves (%.3f of %.3f)" % [th.function(), warm])
	await _steps(10)
	same.call("thawed")
	t.check(th.function() == warm, "and thawed by the clock it is as it was, with nothing written (%.3f, %.3f)" % [th.function(), warm])
	th.severed = true
	same.call("cut off")
	th.severed = false
	same.call("on again")
	t.check(off.is_empty(), "a part's function asked is its function worked out, through every write of what it reads (off: %s)" % [off])
	# And what is made of it: a leg's and an arm's, each the worse of its two parts.
	var sh: VoxelPart = f.by_name.shinR
	var leg0 := f.leg_func("R")
	sh.hp = 40.0
	t.check(f.leg_func("R") < leg0 and f.leg_func("R") == minf(th.function(), sh.function()) * f.cord_legs * f.pelvis_f, "a leg's follows its shin the step it is hurt (%.3f from %.3f)" % [f.leg_func("R"), leg0])
	m.queue_free()

## What a man keeps of his parts between one change and the next (Fighter.leg_func's answers by fn_ver; the mass his legs carry and the limbs
## _no_fling holds back by body_ver) is what he would work out, through every write that changes it.
func test_what_a_man_keeps_of_his_parts_follows_every_change() -> void:
	var m := _match()
	var f: Fighter = m.me.f
	await _steps(10)
	var th: VoxelPart = f.by_name.thighL
	var sh: VoxelPart = f.by_name.shinL
	var off := []
	var same := func(what: String) -> void:
		for side in ["L", "R"]:
			var t2: VoxelPart = f.by_name["thigh" + side]
			var s2: VoxelPart = f.by_name["shin" + side]
			var want := 0.0 if t2.severed or s2.severed else minf(t2._function_now(), s2._function_now()) * f.cord_legs * f.pelvis_f
			for k in 2:   # (the second asking is the kept answer, where one is kept)
				if f.leg_func(side) != want:
					off.append("%s (%s, asking %d: %.4f for %.4f)" % [what, side, k, f.leg_func(side), want])
	same.call("whole")
	var whole := f.leg_func("L")
	sh.hp = 55.0
	same.call("the shin hurt")
	t.check(f.leg_func("L") < whole, "a hurt shin is a weaker leg at the next asking (%.3f from %.3f)" % [f.leg_func("L"), whole])
	th.fracture = 1
	same.call("the thigh cracked")
	th.fractured = true
	same.call("broken through")
	th.fractured = false
	th.fracture = 0
	same.call("set")
	th.hanging = true
	same.call("hanging")
	th.hanging = false
	same.call("on again")
	var some := []
	for i in sh.fx.size():
		if sh.fy[i] < 3:
			some.append(i)
	sh.remove_voxels(some)
	same.call("voxels knocked off the shin")
	f.cord_legs = 0.5
	same.call("the cord half cut")
	f.cord_legs = 1.0
	f.pelvis_f = 0.5
	same.call("the pelvis broken")
	f.pelvis_f = 1.0
	same.call("the pelvis whole")
	var warm := f.leg_func("L")
	sh.frozen_until = VoxelPart.clock() + 0.05
	same.call("a frost on the shin")
	t.check(f.leg_func("L") < warm, "a frozen shin is a weaker leg (%.3f of %.3f)" % [f.leg_func("L"), warm])
	await _steps(10)
	same.call("thawed by the clock")
	t.check(f.leg_func("L") == warm, "and thawed, with nothing written, the leg is what it was (%.3f, %.3f)" % [f.leg_func("L"), warm])
	sh.severed = true
	same.call("the shin cut off")
	t.check(f.leg_func("L") == 0.0, "a leg cut off is no leg")
	sh.severed = false
	same.call("on again")
	t.check(off.is_empty(), "a leg's strength asked is its strength worked out, through every write of what it reads (off: %s)" % [off])
	# The mass his legs carry, and the limbs held back when a weapon presses on him.
	var mass := func() -> float:
		var sum := 0.0
		for p in f.parts:
			if not p.severed:
				sum += p.nominal_mass / (Fighter.LEG_MASS if p.def.get("leg", false) else 1.0)
		return sum
	var limbs := func() -> Array:
		var out := []
		for p in f.parts:
			if not p.severed and p != f.torso:
				out.append(p.part_name)
		return out
	var held := func() -> Array:
		f.struck_frame = Engine.get_physics_frames()   # (a weapon on him: _no_fling goes over his limbs)
		f._no_fling()
		return f._limb_p.map(func(p): return p.part_name)
	await _steps(2)
	t.check(f.body_mass == mass.call(), "whole, his parts weigh what they add up to (%.4f, %.4f)" % [f.body_mass, mass.call()])
	t.check(held.call() == limbs.call(), "and the limbs held back are his parts but the trunk (%d)" % f._limb_p.size())
	var arm_l: VoxelPart = f.by_name.forearmL
	arm_l.severed = true
	await _steps(2)
	t.check(f.body_mass == mass.call() and f.body_mass < m.me.f.torso.nominal_mass * 100.0, "a part cut off is not carried the step after (%.4f, %.4f)" % [f.body_mass, mass.call()])
	t.check(held.call() == limbs.call() and not held.call().has("forearmL"), "nor held back (%d limbs)" % f._limb_p.size())
	arm_l.severed = false
	await _steps(2)
	t.check(f.body_mass == mass.call() and held.call() == limbs.call(), "and on again it is both")
	m.queue_free()

## A part's step of bleeding in its own lines (VoxelPart.bleed_step) is the loop Fighter.control ran over his parts: the sum, the clot, the artery, the stump.
func test_a_parts_bleeding_step_adds_up_as_the_loop_did() -> void:
	var m := _match()
	var f: Fighter = m.me.f
	await _steps(5)
	var p: VoxelPart = f.by_name.forearmR
	var dt := 1.0 / 120.0
	var clot := dt * 0.08
	var clot_k := dt * Fighter.CLOT_K
	p.bleed = 0.7
	p.artery = 0.4
	p.stump = true
	p.stump_t = 3.0
	var sum := 0.3
	sum += 0.7 + 0.4
	var bleed_after := maxf(0.0, 0.7 - clot - 0.7 * clot_k)
	var artery_after := maxf(0.0, 0.4 - dt * VoxelPart.ARTERY_CLOSE)
	var stump_after := 3.0 + dt
	sum += 2.5 * maxf(0.0, 1.0 - stump_after / 12.0)
	var got := p.bleed_step(0.3, dt, 0.0, clot, clot_k)
	t.check(got == sum, "the sum is the loop's (%.9f, %.9f)" % [got, sum])
	t.check(p.bleed == bleed_after and p.artery == artery_after and p.stump_t == stump_after, "the wound closes, the artery and the stump's time run as they did (%.6f %.6f %.6f)" % [p.bleed, p.artery, p.stump_t])
	var dry: VoxelPart = f.by_name.thighL
	dry.bleed = 0.0
	dry.artery = 0.0
	t.check(dry.bleed_step(1.25, dt, 0.0, clot, clot_k) == 1.25 and dry.bleed == 0.0, "a dry part adds nothing and is not written")
	m.queue_free()

func test_prosthetics_work_worse_and_a_blade_arm_cannot_be_dropped() -> void:
	var m := _match()
	var b := Body.empty()
	b.missing = ["shinR", "forearmR", "forearmL"]
	b = Body.apply(Body.apply(Body.apply(b, "peg:shinR"), "blade:forearmR"), "hook:forearmL")
	t.eq(b.prosthetics.get("shinR", ""), "peg", "a peg leg fitted")
	var e = m.spawn_fighter({"kind": "bot", "name": "P", "loadout": {"main": "longsword", "off": "roundShield"}, "team": 0, "pos": Vector3(0, 0, 3), "yaw": 0.0, "body": b})
	e.erase("bot")
	var f: Fighter = e.f
	e.drive = func(_e): return {"mz": 1.0}
	await _steps(300)
	t.eq(f.state, "stand", "he stands and walks on the peg")
	t.check(f.leg_func("R") <= 0.61 and f.leg_func("L") > 0.9, "a peg is never a foot (R %.2f, L %.2f)" % [f.leg_func("R"), f.leg_func("L")])
	t.check(f.weapons.R != null and String(f.weapons.R.design.name) == "Blade arm", "the right arm is a blade")
	t.check(f.release("R") == null and f.throw_weapon("R") == null and f.weapons.R != null, "and it cannot be dropped or thrown")
	t.check(f.weapons.L == null and not f.pick_up("L", m.spawn_loose_weapon(Data.preset("dagger"), Vector3(0, 1, 0))), "a hook holds nothing")
	t.check(f.handling.R < 0.75, "the blade arm swings clumsily (handling %.2f)" % f.handling.R)
	m.queue_free()

func test_the_rare_medicine_heals_one_scar() -> void:
	var b := Body.empty()
	b.scars = {"thighR": [1, 2, 3, 4, 5], "torso": [7, 8]}
	b.fractures = {"thighR": 2}
	var stocked := -1
	for s in range(1, 9):
		if Body.medicine_in_stock(s):
			stocked = s
			break
	var none := -1
	for s in range(1, 9):
		if not Body.medicine_in_stock(s):
			none = s
			break
	t.check(stocked > 0 and none > 0, "in stock on some stages, not on others")
	t.check(not Body.offers(b, none).any(func(o): return String(o.id).begins_with("medicine")), "not every day")
	var o: Array = Body.offers(b, stocked).filter(func(x): return String(x.id).begins_with("medicine"))
	t.eq(o.size(), 1, "the physician has one jar")
	var healed := Body.apply(b, String(o[0].id))
	t.check(not healed.scars.has("thighR") and healed.scars.has("torso"), "it closes the worst scar, only that one")

func test_the_physician_between_rounds_rebuilds_the_man() -> void:
	var m := _match()
	var f: Fighter = m.me.f
	var seen := []
	m.doctor.connect(func(e, b, news): seen.append([e, b, news]))
	await _steps(30)
	f.detach_limb(f.by_name.shinL, {"removed": [], "severed": []})
	m._round_wounds()
	t.eq(seen.size(), 1, "losing a foot takes him to the physician")
	t.check(not m.doctor_wait.is_empty(), "the next round waits for him")
	var nb := Body.apply(seen[0][1], "peg:shinL")
	m.doctor_done(m.me.id, nb)
	await _steps(10)
	t.check(m.doctor_wait.is_empty(), "and goes on when he is back")
	t.check(is_instance_valid(m.me.f) and m.me.f != f and m.me.f.by_name.shinL.prosthetic == "peg", "he comes back on a peg leg")
	m.queue_free()

func test_an_elephant_stomp_crushes_what_it_lands_on() -> void:
	# (What the foot comes down on is what of him the beast's body touches, and that is his trunk, his head or a forearm hanging before it, by a hair of how the beast is drawn and how he
	# stands: in twenty stomps (#444), a man 2.2 to 3 m before it with the beast's hull and his shins cut to what they are drawn as, or either of them not, the crater was 13 to 26 voxels (23 to
	# 26 in his trunk and his head, 13 to 25 in a forearm) and he was knocked down in every one. One man 2.6 m off, and 20 voxels asked, was a trunk's crater: with the hull cut to the sculpt
	# the elephant touches a forearm there. So three distances, and what the least part gives is asked.)
	for zd in [2.2, 2.6, 3.0]:
		var m := _match()
		var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 0, "pos": Vector3(0, 0, zd), "yaw": PI})
		e.erase("bot")
		e.drive = func(_e): return {}
		var v: Fighter = e.f
		m.me.f.teleport(Vector3(0, 0, -12))
		var be = m.spawn_beast({"beast": "elephant", "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 0), "yaw": 0.0, "harmless": true})
		await _steps(60)
		var before: int = v.parts.reduce(func(a, p): return a + p.alive_count, 0)
		m._stomp(be.f)
		await _steps(5)
		var after: int = v.parts.reduce(func(a, p): return a + p.alive_count, 0)
		t.check(before - after >= 10, "%.1f m off: a crater crushed into him (%d voxels)" % [zd, before - after])
		t.check(v.state != "stand", "%.1f m off: and he is knocked off his feet" % zd)
		m.queue_free()
		await get_tree().process_frame

func test_on_one_leg_he_hops() -> void:
	var m := _match()
	var e = m.spawn_fighter({"kind": "bot", "name": "H", "loadout": {"main": "gladius", "off": "roundShield"}, "team": 1, "pos": Vector3(4, 0, 3), "yaw": 0.0})
	e.erase("bot")
	e.drive = func(_e): return {"mz": 1.0}
	var f: Fighter = e.f
	await _steps(2)
	f.detach_limb(f.by_name.shinL, {"removed": [], "severed": []})
	var p0 := f.torso.global_position
	var lo := INF
	var hi := -INF
	for i in 600:
		f.blood = 100.0
		for p in f.parts:
			p.bleed = 0.0
		await get_tree().physics_frame
		if i > 240:
			lo = minf(lo, f.torso.global_position.y)
			hi = maxf(hi, f.torso.global_position.y)
	t.eq(f.state, "stand", "he keeps his one foot")
	t.check(f.torso.global_position.distance_to(p0) > 1.5, "and gets on, hop by hop")
	t.check(hi - lo > 0.05, "rising and dropping with each hop (%.2f m)" % (hi - lo))
	m.queue_free()

## The Elixir of Asclepius: dear, and it gives back all the campaign took (a lost leg, a
## replaced hand, a blind eye, the old wounds); offered only to a body that needs it.
func test_the_elixir_gives_back_everything() -> void:
	var b := Body.sanitize({"missing": ["shinL", "forearmR"], "prosthetics": {"forearmR": "hook"}, "eyes": {"L": "lost"}, "fights": 7})
	b.missing.erase("forearmR")
	var offer := Body.offers(b, 1).filter(func(o): return String(o.id) == "elixir:all")
	t.eq(offer.size(), 1, "the physician has it for a body that needs it")
	t.check(int(offer[0].price) > Body.medicine_price(1), "dearer than the rare medicine (%d)" % int(offer[0].price))
	var whole := Body.apply(b, "elixir:all")
	t.check(whole.missing.is_empty() and whole.prosthetics.is_empty() and whole.eyes.is_empty() and whole.scars.is_empty(), "whole again: %s" % Body.summary(whole))
	t.eq(int(whole.fights), 7, "the fights fought are still his")
	t.check(not Body.offers(Body.empty(), 1).any(func(o): return String(o.id) == "elixir:all"), "not sold to a whole man")
	t.eq(Body.price_of("elixir:all", {}, 1), Body.elixir_price(1), "priced the same at the physician as anywhere")
	for st in [1, 10, 30, 60]:
		var pay := Body.bout_pay(st)
		var pr := Body.elixir_price(st)
		t.check(pr >= pay and pr <= maxi(Body.ELIXIR_MIN, pay * 2), "stage %d: the elixir (%d) costs a bout or two's pay (%d each)" % [st, pr, pay])

## Badly hurt, one button sees to everything the physician's hands can (user: piles of things to
## buy), for less than the lot one at a time.
func test_one_treatment_sees_to_everything() -> void:
	var b := Body.sanitize({"fractures": {"forearmL": 3, "shinR": 2, "ribs": 2}, "fresh": {"torso": [1, 2, 3, 4, 5]}, "scars": {"torso": [1, 2, 3, 4, 5]}})
	var offers := Body.offers(b, 6)
	var all := offers.filter(func(o): return String(o.id) == "heal:all")
	t.eq(all.size(), 1, "one treatment for the lot")
	var sum := 0
	for o in offers:
		if String(o.id).begins_with("set:") or String(o.id).begins_with("stitch:"):
			sum += int(o.price)
	t.check(int(all[0].price) < sum and int(all[0].price) > 0, "cheaper than one at a time (%d against %d)" % [int(all[0].price), sum])
	t.eq(Body.price_of("heal:all", b, 6), int(all[0].price), "priced the same asked again")
	var healed := Body.apply(b, "heal:all")
	t.check((healed.fractures as Dictionary).is_empty() and (healed.fresh as Dictionary).is_empty(), "every bone set and every wound stitched")
	t.check((healed.scars as Dictionary).has("torso"), "the stitched wounds heal into scars: a mark on him, nothing open")
	t.check(not Body.offers(Body.sanitize({"fractures": {"shinR": 1}}), 6).any(func(o): return String(o.id) == "heal:all"), "not offered for a single thing")

## Drunk in the yard, the Elixir gives the hand back there and then, with the weapon in it (he
## was healed and walked on armless, empty-handed, until the next bout: user).
func test_the_elixir_in_the_yard_gives_the_hand_back_at_once() -> void:
	var body0 = Save.get_value("body", {})
	Save.set_value("body", Body.sanitize({"missing": ["forearmR"]}))
	var menu = load("res://scripts/ui/menu.gd").new()
	add_child(menu)
	await get_tree().process_frame
	menu.enter_yard()
	for i in 10:
		await get_tree().physics_frame
	var f: Fighter = menu.match_.me.f
	t.check(f.arm.R.fore.missing and f.weapons.R == null, "he walks in without his right hand, and holds nothing in it")
	menu.set_body(Body.apply(menu.body(), "elixir:all"))
	for i in 10:
		await get_tree().physics_frame
	var g: Fighter = menu.match_.me.f
	t.check(not g.arm.R.fore.missing, "the hand is back on him in the yard")
	t.check(g.weapons.R != null, "and his weapon in it")
	menu._end_match()
	menu.queue_free()
	Save.set_value("body", body0 if body0 is Dictionary else {})
	await get_tree().process_frame

## A bone the physician sets in the yard is whole on him there and then (user: whatever he bought
## at the physician's, the broken arm stayed broken).
func test_a_bone_set_in_the_yard_is_whole_at_once() -> void:
	var body0 = Save.get_value("body", {})
	Save.set_value("body", Body.sanitize({"fractures": {"forearmL": 2, "shinR": 3}}))
	var menu = load("res://scripts/ui/menu.gd").new()
	add_child(menu)
	await get_tree().process_frame
	menu.enter_yard()
	for i in 10:
		await get_tree().physics_frame
	var f: Fighter = menu.match_.me.f
	t.check(f.by_name.forearmL.fractured and f.by_name.shinR.fracture == 3, "he walks in with the forearm broken and the shin broken open")
	var arm0 := f.arm_func("L")
	menu.set_body(Body.apply(menu.body(), "set:forearmL"))
	for i in 10:
		await get_tree().physics_frame
	var g: Fighter = menu.match_.me.f
	t.check(g.by_name.forearmL.fracture == 0 and not g.by_name.forearmL.fractured, "the forearm set: whole on him at once")
	t.check(g.arm_func("L") > arm0 + 0.5, "and the arm works again (%.2f, was %.2f)" % [g.arm_func("L"), arm0])
	t.check(g.by_name.shinR.fracture == 3, "the shin not yet set")
	menu.set_body(Body.apply(menu.body(), "set:shinR"))
	for i in 10:
		await get_tree().physics_frame
	var h: Fighter = menu.match_.me.f
	t.check(h.by_name.shinR.fracture == 0 and h.by_name.shinR.bo_pos.is_empty(), "the open break set: the bone back in")
	t.check(h.leg_func("R") > 0.9, "and the leg bears him (%.2f)" % h.leg_func("R"))
	t.check((menu.body().fractures as Dictionary).is_empty(), "nothing left broken in his save")
	menu._end_match()
	menu.queue_free()
	Save.set_value("body", body0 if body0 is Dictionary else {})
	await get_tree().process_frame

## The rare medicine is for the part of him worst hurt, flesh and bone, and its name says which
## (user: bought for a broken arm, nothing happened and the arm was not healed).
func test_the_rare_medicine_makes_the_worst_part_whole() -> void:
	t.check(Body.medicine_in_stock(3), "in stock at the third bout")
	# A forearm a fifth gone and broken through; a torso with more voxels out, and far less of itself.
	var nf := int(Body.voxel_count("forearmL") * 0.2)
	var nt := nf + 10
	var b := Body.sanitize({"scars": {"forearmL": range(nf), "torso": range(nt)}, "fractures": {"forearmL": 2, "ribs": 1}})
	t.check(float(nt) / Body.voxel_count("torso") < 0.2, "the torso has lost more voxels and less of itself")
	t.eq(Body.worst_wound(b), "forearmL", "the forearm is the worst of him, not the torso with more voxels gone")
	var o: Array = Body.offers(b, 3).filter(func(x): return String(x.id).begins_with("medicine"))
	t.eq(o.size(), 1, "one jar")
	t.eq(String(o[0].id), "medicine:forearmL", "for the forearm")
	t.check(String(o[0].name).contains(Body.label("forearmL")), "and its name says so: " + String(o[0].name))
	var healed := Body.apply(b, String(o[0].id))
	t.check(not healed.scars.has("forearmL") and not healed.fractures.has("forearmL"), "the forearm whole again, flesh and bone")
	t.check(healed.scars.has("torso") and int(healed.fractures.get("ribs", 0)) == 1, "the rest of him as it was")
	# For the torso it knits the ribs and the pelvis with it, for the head the skull.
	var b2 := Body.sanitize({"scars": {"torso": range(20), "head": range(10)}, "fractures": {"ribs": 3, "pelvis": 1, "skull": 2}})
	var h2 := Body.apply(b2, "medicine:torso")
	t.check(not h2.scars.has("torso") and not h2.fractures.has("ribs") and not h2.fractures.has("pelvis") and int(h2.fractures.get("skull", 0)) == 2, "the torso's bones with it, the skull not")
	t.check(not Body.apply(b2, "medicine:head").fractures.has("skull"), "the skull with the head")
	# What the yard asks: an old wound closed, or only the last fight's, which the needle closes.
	t.check(Body.old_wound_closed(b, healed), "an old wound is closed")
	var fr := Body.sanitize({"scars": {"thighR": [1, 2, 3]}, "fresh": {"thighR": [1, 2, 3]}})
	t.check(not Body.old_wound_closed(fr, Body.apply(fr, "stitch:all")), "stitching the last fight's wounds closes no old one")

## The physician offers what the man needs and no more (user: he offered to heal what the man did
## not need): old scars alone are a mark on his skin, so no rare medicine and no elixir for them, and a
## scratch heals by itself and is not stitched; a bone broken under a scar, a lost limb and a real
## wound are what he is for.
func test_the_physician_offers_only_what_the_man_needs() -> void:
	var stocked := 3
	t.check(Body.medicine_in_stock(stocked), "the jar is in stock at the third bout")
	var scars_only := Body.sanitize({"scars": {"torso": range(60), "thighR": range(30), "head": range(12)}})
	t.check(Body.offers(scars_only, stocked).is_empty(), "a man with old scars alone is offered nothing (%s)" % str(Body.offers(scars_only, stocked).map(func(o): return o.id)))
	t.eq(Body.worst_wound(scars_only), "", "and no part of him is the worst hurt")
	var broken := Body.sanitize({"scars": {"forearmL": range(20), "torso": range(60)}, "fractures": {"forearmL": 2}})
	var meds: Array = Body.offers(broken, stocked).filter(func(o): return String(o.id).begins_with("medicine"))
	t.check(meds.size() == 1 and String(meds[0].id) == "medicine:forearmL", "a bone broken under a scar is what the jar is for (%s)" % str(meds.map(func(o): return o.id)))
	t.check(not Body.offers(broken, stocked).any(func(o): return String(o.id) == "elixir:all"), "and a broken bone is no reason for the elixir: the splint sees to it")
	var maimed := Body.sanitize({"missing": ["forearmR"], "scars": {"torso": range(20)}})
	t.check(Body.offers(maimed, stocked).any(func(o): return String(o.id) == "elixir:all"), "a lost limb is what the elixir gives back")
	t.check(not Body.offers(maimed, stocked).any(func(o): return String(o.id).begins_with("medicine")), "and no jar for the scar beside it")
	# A scratch heals by itself; a real wound is for the needle.
	var scratch := Body.merge(Body.empty(), {"lost": [], "holes": {"thighR": [1, 2, 3, 4, 5], "torso": [10, 11]}, "eyes_lost": [], "fractures": {}})
	t.check((scratch.body.fresh as Dictionary).is_empty() and scratch.body.scars.has("thighR"), "a few voxels of scratch: a scar at once, nothing open")
	t.check(not Body.offers(scratch.body, stocked).any(func(o): return String(o.id).begins_with("stitch")), "and nothing to stitch")
	var cut := Body.merge(Body.empty(), {"lost": [], "holes": {"thighR": range(20)}, "eyes_lost": [], "fractures": {}})
	t.check(not (cut.body.fresh as Dictionary).is_empty() and Body.offers(cut.body, stocked).any(func(o): return String(o.id) == "stitch:all"), "a real wound is open, for the needle")

## Bought in the yard, the rare medicine shows on him there and then: the old scar gone from his
## skin, the bone under it whole, the arm working (user: he bought it and nothing happened). An old
## wound is a mark on the skin and a tiny dent at most (the last fight's open wounds are the dents).
func test_the_rare_medicine_in_the_yard_heals_at_once() -> void:
	var body0 = Save.get_value("body", {})
	var n := int(Body.voxel_count("forearmL") * 0.2)
	Save.set_value("body", Body.sanitize({"scars": {"forearmL": range(n), "upperArmR": range(40), "thighR": range(12), "shinL": range(8)}, "fresh": {"thighR": range(12), "shinL": range(8)}, "fractures": {"forearmL": 2}}))
	var menu = load("res://scripts/ui/menu.gd").new()
	add_child(menu)
	await get_tree().process_frame
	menu.enter_yard()
	for i in 10:
		await get_tree().physics_frame
	var f: Fighter = menu.match_.me.f
	var gone := func(g: Fighter, part: String) -> int: return g.by_name[part].fx.size() - g.by_name[part].alive_count
	var marks := func(g: Fighter, part: String, was: Array) -> int:
		var c := 0
		for k in was.size():
			if g.by_name[part].colors[k] != was[k]:
				c += 1
		return c
	var arm_dent: int = gone.call(f, "upperArmR")
	t.check(gone.call(f, "forearmL") <= 6 and arm_dent >= 1 and arm_dent <= 5 and f.by_name.forearmL.fractured, "he walks in with the old wounds as scars on his skin, a tiny dent at the most (%d, %d voxels), and the bone broken" % [gone.call(f, "forearmL"), arm_dent])
	var arm_colours := []
	for k in n:
		arm_colours.append(f.by_name.forearmL.colors[k])
	var arm0 := f.arm_func("L")
	# The forearm: an old scar and a broken bone.
	menu.set_body(Body.apply(menu.body(), "medicine:forearmL"))
	for i in 10:
		await get_tree().physics_frame
	var g: Fighter = menu.match_.me.f
	t.check(marks.call(g, "forearmL", arm_colours) > 0 and not (menu.body().scars as Dictionary).has("forearmL"), "the scar on the forearm gone from his skin at once")
	t.check(g.by_name.forearmL.fracture == 0 and g.arm_func("L") > arm0 + 0.5, "and the bone whole: the arm works again (%.2f, was %.2f)" % [g.arm_func("L"), arm0])
	t.check(gone.call(g, "upperArmR") == arm_dent and gone.call(g, "thighR") == 12, "the rest of him as he was")
	# The upper arm: an old scar, no bone broken under it (nothing else of him changes).
	menu.set_body(Body.apply(menu.body(), "medicine:upperArmR"))
	for i in 10:
		await get_tree().physics_frame
	t.check(not (menu.body().scars as Dictionary).has("upperArmR"), "an old scar alone goes too")
	# The thigh: the last fight's wound, the shin's still open beside it.
	menu.set_body(Body.apply(menu.body(), "medicine:thighR"))
	for i in 10:
		await get_tree().physics_frame
	var k: Fighter = menu.match_.me.f
	t.check(gone.call(k, "thighR") == 0 and gone.call(k, "shinL") == 8, "a fresh wound closed by it closes at once, the other stays open")
	t.check((menu.body().scars as Dictionary).keys() == ["shinL"], "and his save has only the shin left: %s" % str((menu.body().scars as Dictionary).keys()))
	menu._end_match()
	menu.queue_free()
	Save.set_value("body", body0 if body0 is Dictionary else {})
	await get_tree().process_frame

## An old wound is a mark on the skin and a tiny dent at the most (user: a big dent is a disadvantage
## to the man who has it); the last fight's wound is open, a dent, till the needle closes it, and
## closed it heals into a scar there and then.
func test_a_healed_wound_is_a_scar_not_a_dent() -> void:
	var body0 = Save.get_value("body", {})
	Save.set_value("body", Body.sanitize({"scars": {"torso": range(60), "thighR": range(30)}, "fresh": {"thighR": range(30)}}))
	var menu = load("res://scripts/ui/menu.gd").new()
	add_child(menu)
	await get_tree().process_frame
	menu.enter_yard()
	for i in 10:
		await get_tree().physics_frame
	var f: Fighter = menu.match_.me.f
	var gone := func(g: Fighter, part: String) -> int: return g.by_name[part].fx.size() - g.by_name[part].alive_count
	t.check(gone.call(f, "torso") >= 1 and gone.call(f, "torso") <= 5, "an old wound leaves a tiny dent in his trunk (%d voxels of 60)" % gone.call(f, "torso"))
	t.eq(gone.call(f, "thighR"), 30, "the last fight's wound is open: a dent")
	var thigh_colours := []
	for k in 30:
		thigh_colours.append(f.by_name.thighR.colors[k])
	# The needle: the dent fills at once, and the wound is a scar on him.
	menu.set_body(Body.apply(menu.body(), "stitch:all"))
	for i in 5:
		await get_tree().physics_frame
	var th: VoxelPart = menu.match_.me.f.by_name.thighR
	t.check(th.fx.size() - th.alive_count <= 2, "stitched: the open dent is filled, a tiny one left (%d of 30 voxels)" % (th.fx.size() - th.alive_count))
	var paler := 0
	for k in 30:
		if th.colors[k] != thigh_colours[k]:
			paler += 1
	t.check(paler > 0, "and it is a scar on his skin now (%d voxels paler)" % paler)
	t.check((menu.body().scars as Dictionary).has("thighR") and (menu.body().fresh as Dictionary).is_empty(), "his save keeps the scar and nothing is open")
	menu._end_match()
	menu.queue_free()
	Save.set_value("body", body0 if body0 is Dictionary else {})
	await get_tree().process_frame

## Round a blow's hit, a part's voxels within `r` of its outermost voxel: a crater as a blow leaves it.
func _crater(p: VoxelPart, r: float) -> Array:
	var tip := 0
	for i in p.fx.size():
		if p.fx[i] > p.fx[tip]:
			tip = i
	var out := []
	for i in p.fx.size():
		if Vector3(p.fx[i] - p.fx[tip], p.fy[i] - p.fy[tip], p.fz[i] - p.fz[tip]).length() <= r:
			out.append(i)
	return out

## An old wound that has healed shows as the middle of what the blow took, and a hard blow leaves a
## tiny dent at its heart, by how hard it was (user: the scars were huge; a tiny dent where it hit
## would do, depending on the blow): a small wound is marked whole and takes nothing, a big one is
## marked over about half of it and takes a few voxels, never more than a hundredth of the part.
func test_an_old_wound_shows_as_its_middle_and_a_hard_blow_leaves_a_tiny_dent() -> void:
	var m := _match()
	var f: Fighter = m.me.f
	await _steps(30)
	var th: VoxelPart = f.by_name.thighR
	var small := _crater(th, 1.5)
	var medium := _crater(th, 3.0)
	var big := _crater(th, 6.0)
	t.check(small.size() < 12 and medium.size() > small.size() and big.size() > 3 * medium.size(), "craters of three sizes (%d, %d, %d voxels)" % [small.size(), medium.size(), big.size()])
	var cs: Dictionary = th.scar_core(small)
	var cm: Dictionary = th.scar_core(medium)
	var cb: Dictionary = th.scar_core(big)
	t.check((cs.dents as Array).is_empty() and cs.marks.size() == small.size(), "a small wound is marked all over and leaves no dent (%d of %d)" % [cs.marks.size(), small.size()])
	t.check(cm.dents.size() >= 1 and cm.dents.size() <= 3 and cm.marks.size() + cm.dents.size() <= medium.size() and cm.marks.size() >= medium.size() / 3, "a middling one leaves a dent of a voxel or two (%d) and a mark over most of it (%d of %d)" % [cm.dents.size(), cm.marks.size(), medium.size()])
	t.check(cb.dents.size() > cm.dents.size() and cb.dents.size() <= VoxelPart.DENT_MAX and cb.dents.size() <= th.fx.size() / 100, "a hard one a few voxels more, never past the cap (%d, cap %d)" % [cb.dents.size(), VoxelPart.DENT_MAX])
	t.check(cb.marks.size() < big.size() * 0.55 and cb.marks.size() > big.size() / 5, "and is marked over about half of what it took (%d of %d voxels)" % [cb.marks.size(), big.size()])
	# What is marked is the middle: nearer the heart of the wound than what is left out.
	var mid := Vector3.ZERO
	for i in big:
		mid += Vector3(th.fx[i], th.fy[i], th.fz[i])
	mid /= float(big.size())
	var far := 0.0
	for i in cb.marks:
		far = maxf(far, Vector3(th.fx[i], th.fy[i], th.fz[i]).distance_to(mid))
	t.check(far < 7.0 and cb.marks.size() < big.size(), "the mark keeps to the middle of it (out to %.1f voxels)" % far)
	# Built into a man: the dent is taken, the mark is painted, and a wound still open is whole as before.
	var b := Body.empty()
	b.scars = {"thighR": big}
	var m2 := _match()
	m2.me.f.apply_body(b)
	var thigh: VoxelPart = m2.me.f.by_name.thighR
	var gone := thigh.fx.size() - thigh.alive_count
	t.check(gone == cb.dents.size() and gone >= 2, "built into the man, the dent is only what it was worked out to be (%d voxels)" % gone)
	m.queue_free()
	m2.queue_free()

## A guest the physician saw to in the yard is whole on the host's side too, where his fighter
## lives: the host builds him again with the body he has now (Match.peer_body).
func test_a_guest_healed_in_the_yard_is_built_again_by_the_host() -> void:
	var hurt := Body.sanitize({"scars": {"forearmL": range(20)}, "fractures": {"forearmL": 2}})
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "yard", "role": "host", "headless": true, "seed": 3, "decrees": [], "hazards": [], "loadout": {"main": "gladius", "off": ""}, "peers": [{"id": 2, "name": "Friend", "loadout": {"main": "axe"}, "body": hurt}]})
	await _steps(10)
	var guest := func() -> Fighter: return m.humans().filter(func(x): return x.kind == "remote")[0].f
	var f: Fighter = guest.call()
	t.check(f.by_name.forearmL.fractured, "the guest walks the yard with a broken forearm")
	m.peer_body(2, hurt)
	await _steps(2)
	t.check(guest.call() == f, "told the same body again, he is left as he is")
	m.peer_body(2, Body.apply(hurt, "medicine:forearmL"))
	await _steps(10)
	var g: Fighter = guest.call()
	t.check(g != f and g.by_name.forearmL.fracture == 0 and g.by_name.forearmL.alive_count == g.by_name.forearmL.fx.size(), "healed: the host builds him again, whole")
	t.eq(m.humans().size(), 2, "still the two of them in the yard")
	m.queue_free()

## A weapon that fell to the sand with the arm cut off holding it comes back from the bout with
## the chips it had, not "lost" down to its grip.
func test_a_weapon_that_fell_with_its_arm_is_not_lost() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3, "loadout": {"main": "gladius"}})
	var f: Fighter = m.me.f
	for i in 20:
		await get_tree().physics_frame
	t.check(f.weapons.R != null, "a sword in his right hand")
	var fore: VoxelPart = f.arm.R.fore
	var all := PackedInt32Array()
	for i in fore.fx.size():
		if fore.alive[i]:
			all.append(i)
	f.sever(fore, {"severed": [], "removed": []}, all)
	for i in 5:
		await get_tree().physics_frame
	t.check(f.weapons.R == null and f.fell_with_arm.has("R"), "the sword fell with the arm")
	var w := m.my_wear()
	t.check(w.get("R") is Array, "the sword is picked up off the sand, chips and all (%s)" % [w.get("R")])
	m.queue_free()

## A bout won is won (user: came back to the yard badly hurt and bled to death there). The old
## wounds built back into him tear nothing open, over the heart and the liver too: no bleeding,
## no torn heart counting down, the organs healed. And in the yard nothing bleeds at all, a cut
## artery, an open cut and a fresh stump included.
func test_nobody_bleeds_to_death_in_the_yard() -> void:
	var m := _match()
	var f: Fighter = m.me.f
	await _steps(30)
	var tor: VoxelPart = f.torso
	var cap := int(tor.fx.size() * 0.2)
	var hole := []
	for o in [Anatomy.HEART, Anatomy.LIVER, Anatomy.LUNG_L]:
		for i in tor.fx.size():
			if tor.organ[i] == o and hole.size() < cap:
				hole.append(i)
	tor.remove_voxels(hole)
	var r := Body.merge(Body.empty(), Body.snapshot(f))
	t.check(r.body.scars.has("torso") and (r.body.scars.torso as Array).size() >= hole.size() - 1, "the hole through the heart and the liver is kept as a scar (%d voxels)" % hole.size())
	# Built into a man for the next bout: the scar is old, nothing in him is torn now.
	var e2 = m.spawn_fighter({"kind": "bot", "name": "B", "loadout": {"main": "gladius", "off": ""}, "team": 0, "pos": Vector3(3, 0, 0), "yaw": 0.0, "body": r.body})
	e2.erase("bot")
	e2.drive = func(_e): return {}
	var g: Fighter = e2.f
	await _steps(10)
	t.check(g.torso.fx.size() - g.torso.alive_count >= hole.size() - 1, "the dent is there")
	t.check(g.torso.bleed == 0.0 and g.heart_t < 0.0 and g.organ_lost.is_empty(), "and it tears nothing open: bleed %.2f, heart %.2f, organs lost %s" % [g.torso.bleed, g.heart_t, str(g.organ_lost)])
	var b0 := g.blood
	await _steps(240)
	t.check(g.alive and g.blood >= b0 - 0.5, "he does not bleed from it (blood %.1f -> %.1f)" % [b0, g.blood])
	m.queue_free()
	await _steps(2)
	# The yard, with that body: and a fresh cut there, an artery, an open wound and a stump.
	var y := Match.new()
	add_child(y)
	y.setup({"mode": "yard", "headless": true, "seed": 3, "decrees": [], "hazards": [], "loadout": {"main": "gladius", "off": ""}, "body": r.body})
	await _steps(10)
	var h: Fighter = y.me.f
	t.check(h.torso.bleed == 0.0 and h.heart_t < 0.0, "in the yard the old wound is shut (bleed %.2f)" % h.torso.bleed)
	h.by_name.thighR.artery = 3.0
	h.by_name.thighR.bleed = 4.0
	h.torso.bleed = 5.0
	h.by_name.forearmL.stump = true
	h.by_name.forearmL.stump_t = 0.0
	var b1 := h.blood
	await _steps(5 * 120)
	t.check(is_instance_valid(h) and h.alive and h.blood >= b1 - 1.0, "nothing bleeds in the yard: blood %.1f -> %.1f" % [b1, h.blood if is_instance_valid(h) else 0.0])
	t.check(is_instance_valid(h) and h.by_name.thighR.artery == 0.0 and h.torso.bleed == 0.0, "the artery and the cut are staunched")
	y.queue_free()
	await _steps(2)

## The blade arm a physician fitted is that arm's weapon in the next bout, whole: the chips of the
## sword that hand used to hold are not laid on it (by index they tore out its grip: user, no
## control of the arm with the prosthesis); it swings where the mouse sends it; and a hook takes
## up nothing it is handed (bought at the smith, a sword went into the hook).
func test_a_fitted_prosthetic_arm_works_in_the_next_bout() -> void:
	var m := _match()
	await _steps(5)
	var e2 = m.spawn_fighter({"kind": "bot", "name": "P", "loadout": {"main": "gladius", "off": ""}, "team": 0, "pos": Vector3(3, 0, 0), "yaw": 0.0, "worn": {"R": range(0, 30), "L": []}, "body": {"prosthetics": {"forearmR": "blade"}}})
	e2.erase("bot")
	var g: Fighter = e2.f
	var st := {"x": 0.1, "y": 0.15}
	e2.drive = func(_e): return {"main": {"x": st.x, "y": st.y}, "off": {"x": -0.35, "y": 0.1}, "power": true, "look": {"yaw": g.yaw, "pitch": 0.0}}
	await _steps(60)
	var w = g.weapons.R
	t.check(w != null and is_instance_valid(w) and g.fixed_hand.R, "the blade arm in the right hand")
	if w != null and is_instance_valid(w):
		t.eq((w as Weapon).alive_count(), (w as Weapon).vox.size(), "whole: the sword's chips are not laid on it")
	st.x = -1.2
	await _steps(100)
	var at_l: Vector3 = g.torso.global_transform.affine_inverse() * g.hand_world("R")
	st.x = 1.2
	await _steps(100)
	var at_r: Vector3 = g.torso.global_transform.affine_inverse() * g.hand_world("R")
	t.check(at_l.distance_to(at_r) > 0.25, "it swings where the mouse sends it (%.2f m from one side to the other)" % at_l.distance_to(at_r))
	var e3 = m.spawn_fighter({"kind": "bot", "name": "H", "loadout": {"main": "gladius", "off": ""}, "team": 0, "pos": Vector3(-3, 0, 0), "yaw": 0.0, "body": {"prosthetics": {"forearmR": "hook"}}})
	e3.erase("bot")
	e3.drive = func(_e): return {}
	await _steps(10)
	var h: Fighter = e3.f
	t.check(h.weapons.R == null, "the hook holds nothing at the start of the bout")
	h.rearm("gladius", "roundShield")
	await _steps(5)
	t.check(h.weapons.R == null and h.weapons.L != null, "nor what the smith sells him: the shield goes to the good hand, the hook stays empty")
	m.queue_free()
	await _steps(2)

## Each prosthetic is whole from the stump to where the hand or the foot was (user: the blade arm
## had a hole in its middle, with nothing in it): a row of it at every height of the part, the
## end where the blade's grip sits or the foot met the sand included; and it is made of what it is
## made of (leather, iron, bronze, wood), not drawn as skin.
func test_every_prosthetic_is_whole_and_made_of_its_stuff() -> void:
	var m := _match()
	var b := Body.empty()
	b.missing = ["forearmR", "forearmL", "shinL"]
	b = Body.apply(Body.apply(Body.apply(b, "blade:forearmR"), "hook:forearmL"), "peg:shinL")
	var e = m.spawn_fighter({"kind": "bot", "name": "P", "loadout": {"main": "gladius", "off": ""}, "team": 0, "pos": Vector3(0, 0, 3), "yaw": 0.0, "body": b})
	e.erase("bot")
	e.drive = func(_e): return {}
	await _steps(5)
	var f: Fighter = e.f
	for n in ["forearmR", "shinL"]:
		var p: VoxelPart = f.by_name[n]
		var rows := {}
		var stuff := true
		for i in p.fx.size():
			if p.alive[i]:
				rows[p.fy[i]] = true
				stuff = stuff and [1, 4, 5, 13].has(int(p.kinds[i]))
		var gaps := []
		for y in p.grid.y:
			if not rows.has(y):
				gaps.append(y)
		t.check(gaps.is_empty(), "%s (%s): no gap from the stump to the end (rows missing: %s)" % [n, p.prosthetic, str(gaps)])
		t.check(stuff, "%s: leather, iron, bronze and wood, not skin" % n)
	var hook: VoxelPart = f.by_name.forearmL
	var low := hook.grid.y
	for i in hook.fx.size():
		if hook.alive[i]:
			low = mini(low, hook.fy[i])
	t.eq(low, 0, "the hook reaches down to where the hand was")
	m.queue_free()
	await _steps(2)

## On a peg (either leg, or both) a man stands, walks (slower than on two feet, never stopped),
## turns full round without falling, gets up again after a fall and kicks (user: check the leg
## prostheses look right and work right).
func test_a_man_on_a_peg_walks_turns_rises_and_kicks() -> void:
	for pro in [{"shinL": "peg"}, {"shinR": "peg"}, {"shinL": "peg", "shinR": "peg"}]:
		var m := _match()
		m.me.f.teleport(Vector3(10, 0, 10))
		var e = m.spawn_fighter({"kind": "bot", "name": "P", "loadout": {"main": "gladius", "off": ""}, "team": 0, "pos": Vector3(0, 0, -4), "yaw": 0.0, "body": {"prosthetics": pro}})
		e.erase("bot")
		var f: Fighter = e.f
		var st := {"mz": 0.0, "yaw": 0.0, "kick": false}
		e.drive = func(_e): return {"mz": st.mz, "kick": st.kick, "look": {"yaw": st.yaw, "pitch": 0.0}}
		await _steps(240)
		t.eq(f.state, "stand", "%s: he stands" % str(pro.keys()))
		var p0: Vector3 = f.torso.global_position
		st.mz = 1.0
		await _steps(4 * 120)
		var walked := Vector2(f.torso.global_position.x - p0.x, f.torso.global_position.z - p0.z).length()
		t.check(walked > 4.5 and walked < 8.5, "%s: he walks, slower than on two feet (%.1f m in 4 s)" % [str(pro.keys()), walked])
		var fell := false
		for i in 4 * 120:
			st.yaw = TAU * float(i) / (4.0 * 120.0)
			await get_tree().physics_frame
			fell = fell or f.state != "stand"
		t.check(not fell, "%s: he turns full round walking and keeps his feet" % str(pro.keys()))
		st.mz = 0.0
		await _steps(60)
		f.fall(1.5, true)
		var up := -1.0
		for i in 8 * 120:
			await get_tree().physics_frame
			if f.state == "stand":
				up = float(i) / 120.0
				break
		t.check(up >= 0.0 and up < 6.0, "%s: felled, he is up again (%.1f s)" % [str(pro.keys()), up])
		await _steps(60)
		st.kick = true
		await get_tree().physics_frame
		st.kick = false
		var kicked := false
		for i in 60:
			await get_tree().physics_frame
			kicked = kicked or f.kick_timer > 0.0
		t.check(kicked, "%s: and he kicks" % str(pro.keys()))
		m.queue_free()
		await _steps(2)

## The smith works a prosthetic as he hones a blade (user: upgrade the prosthesis at the smith
## like a weapon): two steps, each dearer, never past the last; only on a prosthetic he has; lost
## with it (knocked off in a bout, the elixir), and a new one starts as the physician made it.
func test_the_smith_works_a_prosthetic_step_by_step() -> void:
	var b := Body.empty()
	b.missing = ["forearmR", "shinL"]
	b = Body.apply(Body.apply(b, "blade:forearmR"), "peg:shinL")
	var on: Array = Body.smith_prosthetics(b).keys()
	on.sort()
	t.eq(", ".join(on), "forearmR, shinL", "both on the smith's counter")
	t.eq(Body.pro_level(b, "forearmR"), 0, "as the physician made it")
	var p0 := Body.pro_step_price("blade", 0)
	var p1 := Body.pro_step_price("blade", 1)
	t.check(p0 > 0 and p1 > p0, "each step dearer (%d, then %d)" % [p0, p1])
	t.check(Body.pro_step_price("peg", 0) < p0, "a peg is cheaper to work than a blade arm (%d)" % Body.pro_step_price("peg", 0))
	var r := Body.upgrade_prosthetic(b, "forearmR")
	t.eq(int(r.get("cost", -1)), p0, "the first step at its price")
	t.eq(Body.pro_level(r.body, "forearmR"), 1, "refitted")
	t.eq(Body.pro_level(r.body, "shinL"), 0, "the peg not touched")
	var r2 := Body.upgrade_prosthetic(r.body, "forearmR")
	t.eq(int(r2.get("cost", -1)), p1, "the second step at its price")
	t.eq(Body.pro_level(r2.body, "forearmR"), 2, "a master's work")
	t.check(Body.upgrade_prosthetic(r2.body, "forearmR").has("error"), "nothing finer can be made")
	t.check(Body.upgrade_prosthetic(r2.body, "shinR").has("error"), "no prosthetic, nothing to work on")
	for lv in 3:
		t.check(Body.pro_fn("peg", lv) > Body.pro_fn("peg", lv - 1) if lv > 0 else is_equal_approx(Body.pro_fn("peg", 0), Body.PROSTHETIC_FN.peg), "a peg works better at each step (%.2f)" % Body.pro_fn("peg", lv))
		t.check(Body.pro_fn("hook", lv) < 1.0, "never as well as a hand of his own (%.2f)" % Body.pro_fn("hook", lv))
	# What comes off a save or the wire: only steps on a prosthetic he has, none past the last.
	var s := Body.sanitize({"prosthetics": {"forearmR": "blade"}, "pro_up": {"forearmR": 99, "shinL": 1, "forearmL": "x", "eyeL": 1, "thighR": -4}})
	t.eq(str(s.pro_up), str({"forearmR": 2}), "steps only on his blade arm, at most two")
	t.check((Body.sanitize({"prosthetics": {"forearmR": "blade"}, "pro_up": {"forearmR": -2}}).pro_up as Dictionary).is_empty(), "none below the physician's")
	t.check((Body.sanitize({"pro_up": "junk"}).pro_up as Dictionary).is_empty(), "nothing from junk")
	# Knocked off in a bout: the steps go with it; the new one is the physician's again.
	var lost: Dictionary = Body.merge(r2.body, {"lost": ["forearmR"]}).body
	t.check(not lost.prosthetics.has("forearmR") and not lost.pro_up.has("forearmR"), "the blade arm knocked off, and the smith's work with it")
	t.eq(Body.pro_level(Body.apply(lost, "hook:forearmR"), "forearmR"), 0, "a new hook in its place is the physician's")
	t.check((Body.apply(r2.body, "elixir:all").pro_up as Dictionary).is_empty(), "the elixir gives the arm back: no prosthetic left to have been worked")

## The smith's work tells in the bout and on the sight of it: a refitted blade arm is keener and
## steadier, a refitted peg bears more; the bands and rivets go bronze, then gilt and polished.
func test_a_refitted_prosthetic_works_better_and_shows_it() -> void:
	var m := _match()
	await _steps(5)
	var fs := []
	for lv in 3:
		var e = m.spawn_fighter({"kind": "bot", "name": "P%d" % lv, "loadout": {"main": "gladius", "off": ""}, "team": 0, "pos": Vector3(3.0 * lv - 3.0, 0, 3), "yaw": 0.0, "body": {"prosthetics": {"forearmR": "blade", "shinL": "peg"}, "pro_up": {"forearmR": lv, "shinL": lv}}})
		e.erase("bot")
		e.drive = func(_e): return {"main": {"x": 0.3, "y": 0.2}}
		fs.append(e.f)
	await _steps(60)
	var bronze := []
	for lv in 3:
		var f: Fighter = fs[lv]
		var fore: VoxelPart = f.by_name.forearmR
		t.eq(fore.pro_level, lv, "level %d: fitted as the smith left it" % lv)
		t.check(is_equal_approx(fore.function(), Body.pro_fn("blade", lv)), "level %d: the blade arm works %.2f (%.2f)" % [lv, fore.function(), Body.pro_fn("blade", lv)])
		t.check(is_equal_approx(f.by_name.shinL.function(), Body.pro_fn("peg", lv)), "level %d: the peg bears %.2f" % [lv, f.by_name.shinL.function()])
		var w = f.weapons.R
		t.check(w != null and is_instance_valid(w) and is_equal_approx(float(w.design.sharpness), minf(1.0, 0.85 + 0.05 * lv)), "level %d: the blade's edge %.2f" % [lv, float(w.design.sharpness) if w else -1.0])
		var n4 := 0
		var gilt := 0
		for i in fore.fx.size():
			if fore.alive[i] and fore.kinds[i] == 4:
				n4 += 1
				if fore.colors[i].is_equal_approx(Fighter.PRO_GILT):
					gilt += 1
		bronze.append([n4, gilt])
	t.check(fs[1].handling.R > fs[0].handling.R * 1.1 and fs[2].handling.R > fs[1].handling.R * 1.1, "steadier at each step (handling %.2f, %.2f, %.2f)" % [fs[0].handling.R, fs[1].handling.R, fs[2].handling.R])
	t.check(bronze[1][0] > bronze[0][0], "refitted: more bronze on it (%d, was %d)" % [bronze[1][0], bronze[0][0]])
	t.check(bronze[0][1] == 0 and bronze[1][1] == 0 and bronze[2][1] >= bronze[1][0], "a master's work: its fittings gilt (%d)" % bronze[2][1])
	m.queue_free()
	await _steps(2)

## The smith's job called `title` (a card, or a button on a small screen), found on the screen.
static func _job(root: Node, title: String) -> Control:
	for c in root.find_children("*", "Control", true, false):
		if c.has_meta("job") and String(c.get_meta("job")) == title:
			return c
	return null

## Waits out the hammer's work at the anvil (the job is paid when the last blow has fallen).
func _hammered(root: Node) -> void:
	var sm: SmithScreen = null
	for n in root.find_children("*", "VBoxContainer", true, false):
		if n is SmithScreen:
			sm = n
	var guard := 0
	while sm != null and is_instance_valid(sm) and sm.busy and guard < 600:
		await get_tree().process_frame
		guard += 1
	await get_tree().process_frame

## At the smith's counter in the yard: his prosthetic with the next step and its price; paid,
## the purse is lighter and the man in the yard has the refitted one on him at once.
func test_the_smith_refits_a_prosthetic_in_the_yard() -> void:
	var body0 = Save.get_value("body", {})
	var coins0 = Save.get_value("coins", null)
	Save.set_value("body", Body.sanitize({"missing": ["forearmR"], "prosthetics": {"forearmR": "blade"}}))
	Save.set_value("coins", 500)
	var menu = load("res://scripts/ui/menu.gd").new()
	add_child(menu)
	await get_tree().process_frame
	menu.enter_yard()
	for i in 10:
		await get_tree().physics_frame
	t.eq(menu.match_.me.f.arm.R.fore.pro_level, 0, "he walks in with the physician's blade arm")
	var price := Body.pro_step_price("blade", 0)
	menu.smith_tab = "weapons"
	menu.smith_group = "arms"
	menu.smith_sel = {"kind": "pro", "part": "forearmR"}
	menu.show_screen("yard")
	await get_tree().process_frame
	var step := _job(menu, Loc.t("Refit and rivet"))
	t.check(step != null and bool(step.get_meta("ok")), "the smith offers the first step (%s)" % ("none" if step == null else "shut"))
	if step:
		step.get_meta("cb").call()
		await _hammered(menu)
	for i in 10:
		await get_tree().physics_frame
	t.eq(menu.coins(), 500 - price, "paid for")
	t.eq(Body.pro_level(menu.body(), "forearmR"), 1, "kept in his save")
	t.eq(menu.match_.me.f.arm.R.fore.pro_level, 1, "and on him in the yard at once")
	t.check(menu.match_.me.f.weapons.R != null and menu.match_.me.f.fixed_hand.R, "the blade still his right arm")
	menu.set_body(Body.upgrade_prosthetic(menu.body(), "forearmR").body)
	menu.smith_sel = {"kind": "pro", "part": "forearmR"}
	menu.show_screen("yard")
	await get_tree().process_frame
	var offered: Array = menu.find_children("*", "Control", true, false).filter(func(c): return c.has_meta("job"))
	var said: bool = menu.find_children("*", "Label", true, false).any(func(l): return l.is_visible_in_tree() and l.text == Loc.t("Nothing finer can be made"))
	t.check(offered.is_empty() and said, "a master's work: nothing more offered, and the smith says so")
	var start: int = menu.START_COINS
	menu._end_match()
	menu.queue_free()
	Save.set_value("body", body0 if body0 is Dictionary else {})
	Save.set_value("coins", coins0 if coins0 != null else start)
	await get_tree().process_frame

## A limb cut off passes through the man it came off for as long as it lies in him, however long
## that is, and is solid to him only once clear of him. (Made solid after a few seconds whether
## clear or not, a dummy's leg lying in the leg he stood on was thrown out by the solver, and again
## each time his foot came down on it: it jumped about the arena on its own, user.)
func test_a_severed_leg_inside_him_is_not_thrown_out() -> void:
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	var e = m.spawn_fighter({"kind": "bot", "name": "D", "loadout": {}, "team": 1, "pos": Vector3(0, 0, 0), "yaw": 0.0})
	e.erase("bot")
	e.drive = func(_e): return {}
	var f: Fighter = e.f
	await _steps(60)
	var leg: VoxelPart = f.by_name.shinL
	var stand: VoxelPart = f.by_name.shinR
	f.detach_limb(leg, {"removed": [], "severed": []})
	# Laid along the shin he stands on, inside it, for nine seconds (past the twenty checks after
	# which a piece used to be made solid to him whether clear of him or not).
	for i in 120 * 9:
		f.blood = 100.0
		leg.global_transform = stand.global_transform
		leg.linear_velocity = Vector3.ZERO
		leg.angular_velocity = Vector3.ZERO
		await get_tree().physics_frame
	t.check(leg.get_collision_exceptions().has(stand), "nine seconds inside the leg he stands on, the cut-off shin still passes through it")
	var fastest := 0.0
	var p0 := leg.global_position
	for i in 120 * 3:
		f.blood = 100.0
		await get_tree().physics_frame
		fastest = maxf(fastest, leg.linear_velocity.length())
	t.check(fastest < 3.0, "let go, it is not thrown out of him (fastest %.2f m/s, moved %.2f m)" % [fastest, leg.global_position.distance_to(p0)])
	m.queue_free()

## A piece cut off lies on the sand where it fell and stays there, its owner alive or not (user
## video: a piece on the floor hopping up and dropping back again and again, for no reason). Where
## a man's parts are kept above the sand it is measured as what is left of it (the end it was cut
## from is air), it carries its weight where its flesh is (so it lies, and does not stand up on the
## cut), and lying still it sleeps until something moves it.
func test_a_piece_cut_off_lies_still_by_its_living_owner() -> void:
	Social.yield_on = false   # (a man with no hand left gives himself up and kneels: this test is about the pieces, and the man is to stand there)
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	var e = m.spawn_fighter({"kind": "bot", "name": "D", "loadout": {}, "team": 1, "pos": Vector3(0, 0, 0), "yaw": 0.0})
	e.erase("bot")
	e.drive = func(_e): return {}
	var f: Fighter = e.f
	await _steps(60)
	# The elbow end of one forearm, a fifth of it (the rest of its box, towards the hand, is air),
	# and the hand end of the other, a third of it.
	var top: VoxelPart = f.by_name.forearmL
	var far: VoxelPart = f.by_name.forearmR
	for cut in [[top, 0.8, true], [far, 0.35, false]]:
		var p: VoxelPart = cut[0]
		var keep := PackedInt32Array()
		for i in p.fx.size():
			if p.alive[i] and (p.fy[i] >= p.grid.y * float(cut[1])) == bool(cut[2]):
				keep.append(i)
		f.sever(p, {"removed": [], "severed": []}, keep)
	t.check(top.center_of_mass.y > top.half_ext.y * 0.5 and far.center_of_mass.y < -far.half_ext.y * 0.4, "each piece carries its weight where its flesh is (at %.3f and %.3f of boxes %.3f long each way)" % [top.center_of_mass.y, far.center_of_mass.y, top.half_ext.y])
	# The first set down on its cut a pace from him, the air of its box under the sand; the other
	# laid flat on the sand at his other side.
	top.global_transform = Transform3D(Basis(), Vector3(1.2, 0.0, 0.0))
	top.global_position.y += 0.002 - top.low_y()
	far.global_transform = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(-1.2, 0.0, 0.0))
	far.global_position.y += 0.002 - far.low_y()
	for p: VoxelPart in [top, far]:
		p.linear_velocity = Vector3.ZERO
		p.angular_velocity = Vector3.ZERO
	var y0 := top.global_position.y
	t.check(y0 - top.half_ext.y < -0.25 * f.S, "by its whole box the first is deep under the sand (%.2f m): what lifted it out again and again" % (y0 - top.half_ext.y))
	var rose := 0.0
	var fastest := 0.0
	for i in 120 * 4:
		f.blood = 100.0
		await get_tree().physics_frame
		rose = maxf(rose, absf(top.global_position.y - y0))
		if i > 60:
			fastest = maxf(fastest, maxf(top.linear_velocity.length(), far.linear_velocity.length()))
	t.check(f.alive and f.state == "stand", "its owner stands there alive (%s)" % f.state)
	t.check(rose < 0.02 and fastest < 0.1, "the piece on its cut stays where it lies (it rose or sank %.3f m; fastest %.2f m/s)" % [rose, fastest])
	t.check(absf(far.global_transform.basis.y.y) < 0.35, "the hand end lies flat, it does not stand up on its cut (its length %.2f upright)" % absf(far.global_transform.basis.y.y))
	t.check(top.sleeping and far.sleeping, "lying still, they sleep (%s, %s)" % [str(top.sleeping), str(far.sleeping)])
	# Kicked, a sleeping piece moves, and lies still again.
	var from := far.global_position
	far.apply_central_impulse(Vector3(0.0, 0.2, 1.2) * far.mass)
	await _steps(40)
	t.check(far.global_position.distance_to(from) > 0.05, "kicked, it moves (%.2f m)" % far.global_position.distance_to(from))
	for i in 120 * 4:
		f.blood = 100.0
		await get_tree().physics_frame
	t.check(far.sleeping and far.linear_velocity.length() < 0.01, "and lies still again (asleep %s, %.2f m/s)" % [str(far.sleeping), far.linear_velocity.length()])
	# Asleep on something that is then taken from under it (a body carried off the sand), it does
	# not hang there in the air: it wakes and falls.
	var block := StaticBody3D.new()
	var bs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 0.4, 0.6)
	bs.shape = box
	block.add_child(bs)
	block.collision_layer = VoxelPart.LAYER_WORLD
	m.add_child(block)
	block.global_position = Vector3(3.0, 0.2, 0.0)
	top.global_transform = Transform3D(Basis(), Vector3(3.0, 0.4, 0.0))
	top.global_position.y += 0.402 - top.low_y()
	top.sleeping = false
	for i in 120 * 4:
		f.blood = 100.0
		await get_tree().physics_frame
	t.check(top.sleeping and top.low_y() > 0.35, "set on a block, it sleeps there (asleep %s, its underside %.2f m up)" % [str(top.sleeping), top.low_y()])
	block.queue_free()
	for i in 120 * 2:
		f.blood = 100.0
		await get_tree().physics_frame
	t.check(top.low_y() < 0.05, "the block gone from under it, it falls to the sand (its underside %.2f m up, asleep %s)" % [top.low_y(), str(top.sleeping)])
	Social.yield_on = true
	m.queue_free()

## A brain hurt in a fight (user: the potion that makes the whole body whole must treat brain damage): read off him after the fight, kept (the ringing it leaves does not clear, and
## nor does the hurt between fights), built back into him in the next, and given back by the Elixir and nothing cheaper (no needle or splint mends a brain).
func test_a_hurt_brain_is_kept_and_only_the_elixir_gives_it_back() -> void:
	t.check(absf(float(Body.sanitize({"brain": 0.3}).brain) - 0.3) < 1e-6, "a brain hurt that much is kept")
	t.eq(float(Body.sanitize({"brain": 0.05}).brain), 0.0, "a little heals of itself, as a scratch does")
	t.check(absf(float(Body.sanitize({"brain": 7.0}).brain) - 0.9) < 1e-6, "and never more than 0.9")
	for junk in ["x", -1.0, NAN, INF, null, [1], {}]:
		t.eq(float(Body.sanitize({"brain": junk}).brain), 0.0, "garbage is no hurt (%s)" % str(junk))
	t.eq(float(Body.empty().brain), 0.0, "a whole man's brain is whole")
	var snap := {"lost": [], "holes": {}, "eyes_lost": [], "fractures": {}, "brain": 0.3}
	var r := Body.merge(Body.empty(), snap)
	t.check(absf(float(r.body.brain) - 0.3) < 1e-6, "the fight's harm to his brain is kept")
	t.check(r.news.has(Loc.t("a damaged brain")) and r.doctor, "he is told so and taken to the physician (%s)" % str(r.news))
	t.check(Body.summary(r.body).contains(Loc.t("a damaged brain")), "the summary says so: " + Body.summary(r.body))
	var scratch := Body.merge(Body.empty(), {"lost": [], "holes": {}, "eyes_lost": [], "fractures": {}, "brain": 0.06})
	t.check(float(scratch.body.brain) == 0.0 and not scratch.doctor and scratch.news.is_empty(), "a scratch of a brain is nothing")
	# It does not mend of itself, and a worse hurt is kept.
	var again := Body.merge(r.body, {"lost": [], "holes": {}, "eyes_lost": [], "fractures": {}, "brain": 0.0})
	t.check(absf(float(again.body.brain) - 0.3) < 1e-6, "he does not mend between fights")
	var worse := Body.merge(r.body, {"lost": [], "holes": {}, "eyes_lost": [], "fractures": {}, "brain": 0.55})
	t.check(absf(float(worse.body.brain) - 0.55) < 1e-6 and worse.news.has(Loc.t("a damaged brain")) and worse.doctor, "a worse hurt is kept, and told again")
	# The cure: the Elixir, for a man whose only hurt is his brain, and nothing cheaper.
	var offers := Body.offers(r.body, 3)
	t.eq(offers.filter(func(o): return String(o.id) == "elixir:all").size(), 1, "the Elixir is the physician's to sell him")
	t.eq(offers.size(), 1, "and he has nothing else for it (%s)" % str(offers.map(func(o): return o.id)))
	for id in ["stitch:all", "heal:all", "medicine:head", "set:skull"]:
		t.check(absf(float(Body.apply(r.body, id).brain) - 0.3) < 1e-6, "%s leaves it as it was" % id)
	var whole := Body.apply(Body.sanitize({"brain": 0.6, "fights": 5}), "elixir:all")
	t.eq(float(whole.brain), 0.0, "the Elixir gives the brain back")
	t.eq(int(whole.fights), 5, "the fights fought are still his")

## The brain carried from one fight into the next: read off the man (bruised and torn together), and the man built with it rings as much from the first step, on top of what he is
## dealt, till he has the Elixir.
func test_a_hurt_brain_goes_into_the_next_fight_with_him() -> void:
	var m := _match()
	var f: Fighter = m.me.f
	await _steps(20)
	f.organ_bruise[Anatomy.BRAIN] = 0.2
	f.organ_lost[Anatomy.BRAIN] = int(0.1 * float(f.organ_total[Anatomy.BRAIN]))
	f._brain_changed()
	var snap := Body.snapshot(f)
	t.check(absf(float(snap.brain) - 0.3) < 0.02, "read off him: a bruise of 0.2 and a tenth torn make 0.3 (%.2f)" % float(snap.brain))
	var r := Body.merge(Body.empty(), snap)
	var spawn := func(body: Dictionary, x: float) -> Fighter:
		var e = m.spawn_fighter({"kind": "bot", "name": "N", "loadout": {"main": "gladius", "off": "roundShield"}, "team": 0, "pos": Vector3(x, 0, 0), "yaw": 0.0, "body": body})
		e.erase("bot")
		e.drive = func(_e): return {}
		return e.f
	var g: Fighter = spawn.call(r.body, 3.0)
	await _steps(30)
	var want := 0.3 / Fighter.BRAIN_DEATH * Fighter.BRAIN_FLOOR
	t.check(absf(g.brain_floor - want) < 0.02, "he goes in with the ringing that hurt leaves (%.3f of %.3f)" % [g.brain_floor, want])
	t.check(g.ringing() >= g.brain_floor - 0.001 and g.ringing() > 0.25, "from the first step, and it does not clear (%.3f)" % g.ringing())
	t.eq(g.organ_lost.get(Anatomy.BRAIN, 0), 0, "none of it is torn voxels he must lose again")
	t.check(g.pace_now < f.pace_now * 0.99 or g.pace_now < 0.95, "and he walks slower for it (%.3f)" % g.pace_now)
	# What he is dealt in the fight is on top of it, never past the most a brain can lose.
	g.organ_bruise[Anatomy.BRAIN] = float(g.organ_bruise[Anatomy.BRAIN]) + 0.2
	g._brain_changed()
	t.check(g.brain_floor > want + 0.15, "a blow in the fight adds to it (%.3f)" % g.brain_floor)
	var snap2 := Body.snapshot(g)
	t.check(float(snap2.brain) > float(snap.brain) + 0.15, "and what is read off him then is all of it (%.2f)" % float(snap2.brain))
	# With the Elixir he goes in whole.
	var h: Fighter = spawn.call(Body.apply(r.body, "elixir:all"), -3.0)
	await _steps(30)
	t.check(h.brain_floor == 0.0 and h.ringing() < 0.01 and float(h.organ_bruise.get(Anatomy.BRAIN, 0.0)) == 0.0, "whole again, he rings no more (%.3f)" % h.ringing())
	m.queue_free()
