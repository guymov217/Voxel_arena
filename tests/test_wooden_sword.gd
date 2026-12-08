extends Node
## The wooden sword at the smith's (the owner: "add a wooden sword to the campaign, to buy at the smith, in a party and alone"): a plain wooden sword, light, blunt and cheap, on the rack
## among the swords; bought as any ware is, with the purse; carried into a party's campaign in the guest's own arms, as a ware or as a design, whole.

var t

func _wood() -> Dictionary:
	return Data.preset("woodenSword")

func test_it_is_a_plain_wooden_blunt_sword_and_not_the_rudis() -> void:
	var d := _wood()
	t.eq(String(d.get("name", "")), "Wooden Sword", "by its name")
	var stuff := {}
	var jobs := {}
	for v in d.voxels:
		stuff[String(v[3])] = true
		jobs[String(v[4])] = true
	t.eq(stuff.keys(), ["wood"], "wood from pommel to point, no metal and no gold in it")
	t.check(jobs.has("grip") and jobs.has("blunt") and not jobs.has("edge") and not jobs.has("point"), "a grip and blunt blocks, no edge and no point (%s)" % str(jobs.keys()))
	var st := ForgeLib.compute_stats(d)
	t.check(bool(st.hasGrip) and not bool(st.tooHeavy), "a weapon a hand can hold")
	t.check(float(st.cut) == 0.0 and float(st.pierce) == 0.0 and float(st.crush) > 0.0, "it cannot cut or pierce, it bruises (crush %.3f)" % float(st.crush))
	var stick := ForgeLib.compute_stats(Data.shop.stick)
	t.check(float(st.crush) > 2.0 * float(stick.crush) and float(st.reach) > float(stick.reach), "a better thing than the training stick: it reaches farther (%.2f against %.2f m) and bruises more (%.3f against %.3f)" % [float(st.reach), float(stick.reach), float(st.crush), float(stick.crush)])
	t.check(float(st.mass) < 1.0, "light: %.2f kg" % float(st.mass))
	t.check(absf(float(st.mass) - float(d.stats.mass)) < 0.01 and absf(float(st.reach) - float(d.stats.reach)) < 0.01 and absf(float(st.swingSpeed) - float(d.stats.swingSpeed)) < 0.01, "its stats as the forge reckons them")
	var cells := {}
	for v in d.voxels:
		cells[Vector3i(int(v[0]), int(v[1]), int(v[2]))] = [v[3], v[4]]
	t.eq(ForgeLib.pieces(cells).size(), 1, "in one piece")
	# The freedman's wooden sword stays the end of the campaign's prize: gold on it, its own durability, and another name.
	var rudis := Data.preset("rudis")
	t.check(String(rudis.name) == "Rudis" and rudis.voxels.any(func(v): return v[3] == "gold") and float(rudis.get("durability", 1.0)) > 1.0, "the Rudis is still the prize, with its gold and its durability")
	t.check(not d.has("durability"), "the one at the smith's has no more durability than its wood")
	t.check(Combat._preset_key(d) == "woodenSword" and Combat._preset_key(rudis) == "rudis", "each is told by its name")

func test_it_is_on_the_rack_among_the_swords_for_what_it_is_worth() -> void:
	var keys: Array = Arms.bases().map(func(b): return String(b.key))
	t.check(keys.has("woodenSword") and keys.find("woodenSword") == keys.find("falx") + 1, "on the rack, after the swords")
	var b := Arms.base("woodenSword")
	t.check(not b.is_empty() and String(b.slot) == "main" and String(b.name) == "Wooden Sword", "a weapon of the main hand")
	var price := Arms.base_price(b)
	t.check(price >= Arms.power_price(_wood()), "not sold under its worth (%d)" % price)
	t.check(price > Arms.sale_price(_wood()), "dearer than the smith pays for it, so no buying it to sell it again (%d against %d)" % [price, Arms.sale_price(_wood())])
	t.check(price <= Arms.base_price(Arms.base("dagger")), "no dearer than the cheapest steel on the rack (%d against the dagger's %d)" % [price, Arms.base_price(Arms.base("dagger"))])
	t.eq(Arms.family(_wood()), "blunt", "a blunt weapon by its blocks")
	t.check(not Arms.sharpenable(_wood()), "there is no edge to hone")
	t.check(Arms.off_hand_ok("woodenSword"), "it can be had for the off hand too")

func test_buying_it_takes_the_price_and_fills_the_hand_of_the_stick() -> void:
	var r := Arms.buy(Arms.empty(), "woodenSword")
	t.check(not r.has("error") and r.side == "R" and String(r.arms.main.name) == "Wooden Sword", "into the hand that held the stick")
	t.eq(int(r.cost), Arms.base_price(Arms.base("woodenSword")), "at its price")
	t.eq(int(r.trade_in), 0, "the stick fetches nothing")
	var both := Arms.buy(Arms.buy(Arms.buy(Arms.empty(), "gladius").arms, "dagger").arms, "woodenSword")
	t.check(both.has("choose") and both.choose.size() == 2, "with both hands full he is asked which weapon the smith takes")
	var off := Arms.buy(Arms.empty(), "woodenSword", "", "L")
	t.check(off.side == "L" and Arms.is_stick(off.arms.main) and String(off.arms.off.name) == "Wooden Sword", "for the off hand beside the stick")
	var sold := Arms.sell(r.arms, "R")
	t.eq(int(sold.cost), -Arms.sale_price(_wood()), "sold back it fetches half its worth")
	t.check(Arms.is_stick(sold.arms.main), "and the hand has the stick again")

## The smith's temper card says why it cannot be done: a wooden weapon has no iron or bronze to temper, and is not "already steel" (a steel one is).
func test_the_smith_does_not_call_a_wooden_sword_steel() -> void:
	t.eq(Arms.upgrade_why_not("temper", _wood()), "no iron or bronze to temper", "the wooden sword")
	t.eq(Arms.upgrade_why_not("temper", Data.shop.stick), "no iron or bronze to temper", "and the stick")
	t.eq(Arms.upgrade_why_not("temper", Data.preset("gladius")), "", "a gladius is not steel yet, and can be tempered")
	var tempered: Dictionary = Match.temper(Data.preset("gladius"), "steel")
	t.eq(Arms.upgrade_why_not("temper", tempered), "already steel", "and once it is steel it is steel already")
	t.eq(Arms.upgrade_why_not("whetstone", _wood()), "no edge to hone", "and there is no edge to hone on it")

func test_the_twists_of_the_forge_that_fit_it_are_a_grip_and_a_throw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for round_ in 6:
		var deal := ForgeLib.deal_ware_twists("woodenSword", rng)
		t.check(deal.size() >= 1 and deal.all(func(k): return ["twoHanded", "throwable"].has(k)), "no twist that would do nothing to wood (%s)" % str(deal))
	var big := ForgeLib.build_from_ware("woodenSword", ["twoHanded", "razor", "gold"])
	t.check(bool(big.get("twoHanded", false)) and big.voxels.size() == _wood().voxels.size() and big.voxels.all(func(v): return v[3] == "wood"), "the forge puts on it what fits and leaves its wood alone")

## The smith's screen: it is among the wares, and Buy pays for it from the purse into the hand.
func test_the_smiths_screen_sells_it_and_the_purse_pays() -> void:
	Save.set_value("coins", 300)
	var menu = load("res://scripts/ui/menu.gd").new()
	add_child(menu)
	await get_tree().process_frame
	t.check(Arms.is_stick(menu.arms().main), "he starts with the stick")
	menu.smith_tab = "weapons"
	menu.smith_group = "sale"
	menu.smith_sel = {"kind": "base", "key": "woodenSword"}
	menu.show_screen("yard")
	await get_tree().process_frame
	var names: Array = menu.find_children("*", "Label", true, false).map(func(l): return String((l as Label).text))
	t.check(names.has(Loc.t("Wooden Sword")), "its name on the screen (%s)" % str(names.slice(0, 6)))
	var buy: Button = null
	for b in menu.find_children("*", "Button", true, false):
		if String((b as Button).text) == Loc.t("Buy"):
			buy = b
	t.check(buy != null and not buy.disabled, "the Buy button, not shut")
	if buy != null:
		buy.pressed.emit()
		await get_tree().process_frame
	t.eq(String(menu.arms().main.name), "Wooden Sword", "in his hand")
	t.eq(menu.coins(), 300 - Arms.base_price(Arms.base("woodenSword")), "paid from the purse")
	# With too little in the purse the Buy button is shut.
	Save.set_value("coins", 10)
	menu.set_arms(Arms.empty())
	menu.show_screen("yard")
	await get_tree().process_frame
	var shut: Button = null
	for b in menu.find_children("*", "Button", true, false):
		if String((b as Button).text) == Loc.t("Buy"):
			shut = b
	t.check(shut != null and shut.disabled, "10 denarii do not buy it")
	menu.queue_free()
	await get_tree().process_frame

## In a party: a guest buys in his own save, tells the host what he holds, and the host fights him as that. What comes over the wire is a design (the campaign's arms) or the name of a
## ware (the other modes' kits); both are taken whole.
func test_a_guest_carries_it_into_a_party_whole() -> void:
	var bought: Dictionary = Arms.buy(Arms.empty(), "woodenSword").arms
	var sent := Net.sanitize_loadout(Arms.loadout(bought))
	t.check(sent.main is Dictionary and String(sent.main.name) == "Wooden Sword" and sent.main.voxels.size() == _wood().voxels.size(), "a design over the wire comes through whole")
	var same := true
	for i in _wood().voxels.size():
		var a: Array = _wood().voxels[i]
		var b: Array = sent.main.voxels[i]
		same = same and int(a[0]) == int(b[0]) and int(a[1]) == int(b[1]) and int(a[2]) == int(b[2]) and String(a[3]) == String(b[3]) and String(a[4]) == String(b[4])
	t.check(same, "block for block")
	t.eq(Net.sanitize_loadout({"main": "woodenSword"}).main, "woodenSword", "and by its name it is a weapon there is")
	t.check(Net.clean_design(_wood()) != null, "cleaned like any ware")
	t.eq(String(Arms.sanitize({"main": sent.main}).main.name), "Wooden Sword", "and kept in his own save as it comes back")
	# The host builds the guest's man from it.
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3})
	var e = m.spawn_fighter({"kind": "bot", "name": "Guest", "loadout": sent, "team": 1, "pos": Vector3(4, 0.1, 0), "yaw": PI / 2.0})
	e.erase("bot")
	e.drive = func(_e): return {}
	for i in 120:
		await get_tree().physics_frame
	var f: Fighter = e.f
	t.check(f.weapons.R != null and String(f.weapons.R.design.name) == "Wooden Sword", "the host puts it in his right hand")
	t.check(absf(float(f.weapons.R.mass) - float(ForgeLib.compute_stats(_wood()).mass)) < 0.05, "weighing what it weighs (%.2f kg)" % float(f.weapons.R.mass))
	t.check(f.alive and f.state == "stand", "and he stands with it")
	m.queue_free()
	await get_tree().process_frame

## The new line is in every language, and none of them calls it what the prize is called.
func test_every_language_has_its_name_and_not_the_rudis() -> void:
	var cat := _read("res://i18n/catalog.json")
	t.check(cat.has("Wooden Sword"), "in the catalog of lines")
	for l in Loc.LANGS:
		var c: String = l[0]
		if c == "en":
			continue
		var d := _read("res://i18n/%s.json" % c)
		t.check(d.has("Wooden Sword") and String(d["Wooden Sword"]).strip_edges() != "", "%s: translated" % c)
		t.check(String(d.get("Wooden Sword", "")) != String(d.get("Rudis", "")), "%s: not the Rudis's name (%s)" % [c, String(d.get("Wooden Sword", ""))])

func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f else null
	return d if d is Dictionary else {}
