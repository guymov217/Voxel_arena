extends Node
var t

func test_smith_cannot_pay_for_cycling_a_stock_item() -> void:
	for b in Arms.bases():
		var result = Arms.buy(Arms.empty(),b.key)
		var side: String = result.side
		var item = result.arms.main if side == "R" else result.arms.off
		var sale := Arms.sale_price(item)
		if b.key == "roundShield":
			var again := Arms.buy(result.arms,b.key)
			print("SHIELD_PRICE purchase=%d sale=%d repeat_cost=%d" % [result.cost,sale,again.cost])
			t.eq(result.cost,70,"keep the existing purchase price")
			t.check(again.cost > 0, "a direct exchange cannot generate money or a free repair")
		t.check(sale < result.cost,"%s cannot be resold for the shop price or more (%d of %d)" % [b.key,sale,result.cost])
		var reloaded := Arms.sanitize(JSON.parse_string(JSON.stringify(result.arms)))
		t.eq(-Arms.sell(reloaded,side).cost,sale,"reload preserves credit for "+str(b.key))

func test_discount_cannot_be_cashed_at_the_anvil() -> void:
	for key in ["roundShield","scutum"]:
		var purchase := Arms.buy(Arms.empty(),key)
		var d: Dictionary = purchase.arms.off
		t.eq(Arms.sale_price(d), purchase.cost / 2, "credit uses the amount spent")
		var editor := preload("res://scripts/ui/forge.gd").new()
		editor.design = d.duplicate(true)
		editor._set_basis(d)
		editor._load_cells(d)
		t.eq(editor._reshape_price(),0,"no cost for opening the anvil")
		var keeps := []
		editor.done = func(item, cost): keeps.append([item, cost])
		editor.cells.clear()
		editor.cells[Vector3i.ZERO] = ["wood","grip",0]
		var quote := int(editor._price_now()[0])
		editor._take()
		t.eq(keeps.size(),1,"editable shield")
		if not keeps.is_empty():
			t.check(keeps[0][0].has("stock_discount"), "stock-sale terms survive the anvil")
			t.eq(keeps[0][1],quote,"confirmed credit matches quote")
			t.check(-quote + Arms.sale_price(keeps[0][0]) <= purchase.cost,"salvage and resale cannot exceed purchase")
		editor.free()

func test_refundable_material_never_exceeds_the_price_of_stock() -> void:
	for b in Arms.bases():
		var p := Arms.buy(Arms.empty(), b.key)
		var d: Dictionary = p.arms.main if p.side == "R" else p.arms.off
		var value := Arms.value(d)
		var basis := value - Arms.unpaid_materials(d)
		print("BASIS ", b.key, " price=", p.cost, " value=", value, " salvage=", basis)
		t.check(basis <= p.cost, "forge salvage capped on " + str(b.key))

func test_free_stick_cannot_be_stripped_and_sold_by_renaming() -> void:
	var d: Dictionary = Arms.empty().main
	var editor := preload("res://scripts/ui/forge.gd").new()
	editor.design = d.duplicate(true)
	editor._set_basis(d)
	editor.design.name = "Reworked stick"
	editor._load_cells(d)
	var keeps := []
	editor.done = func(item, cost): keeps.append([item, cost])
	editor.cells.clear()
	editor.cells[Vector3i.ZERO] = ["wood","grip",0]
	editor._take()
	t.eq(keeps.size(), 1, "one grip can be kept")
	if not keeps.is_empty():
		var net := Arms.sale_price(keeps[0][0]) - int(keeps[0][1])
		print("STICK_RESHAPE repeat_profit=", net)
		t.eq(net, 0, "the free replacement stick cannot be harvested repeatedly")
	editor.free()

func test_rack_roundtrip_never_repairs_either_piece() -> void:
	var a: Dictionary = Arms.buy(Arms.buy(Arms.empty(), "gladius").arms, "roundShield").arms
	a = Arms.add_wear(a, {"R": [1, 4], "L": [2, 8, 9]})
	var repair := Arms.repair_cost(a, "L")
	var missing := Body.sanitize({"missing": ["forearmL"]})
	var shelf: Dictionary = Arms.fit_hands(a, missing).arms
	var restored := Arms.sanitize(JSON.parse_string(JSON.stringify(shelf)))
	var screen := SmithScreen.new()
	screen.a = restored
	var preview: Dictionary = screen._weapon_of({"kind":"rack","i":0})
	t.eq(preview.voxels.size(), a.off.voxels.size() - 3, "rack shows the existing chips")
	t.eq(restored.rack[0].voxels.size(), a.off.voxels.size(), "preview does not mutate design")
	screen.free()
	var swapped: Dictionary = Arms.take_from_rack(restored, 0, "R").arms
	t.eq(Arms.repair_cost(swapped, "R"), repair, "shield still needs repair after reload and swap")
	t.eq(Arms.sale_price(swapped.main), 35, "shield credit also survives")
	var sword: Dictionary = Arms.take_from_rack(swapped, 0, "R").arms
	t.eq(sword.wear.R, a.wear.R, "sword is still damaged")
	t.eq(Arms.repair(sword, "R").cost, Arms.repair_cost(a, "R"), "same actual repair charge")

func test_hone_and_dull_cycle_has_no_profit() -> void:
	var d := {"name": "Wide blade", "sharpness": 0.8, "voxels": [[0, 0, 0, "wood", "grip"]]}
	for i in 150:
		d.voxels.append([i % 5 - 2, i / 5 + 1, 0, "steel", "edge"])
	var result := Arms.upgrade({"main":d}, "R", "whetstone")
	var honed: Dictionary = result.arms.main
	var added := Arms.value(honed) - Arms.value(d)
	t.check(added > int(result.cost), "exercise the high value edge case")
	t.eq(added - Arms.unpaid_materials(honed), result.cost, "only the honing fee can be returned")
	t.eq(d.sharpness, 0.8, "source left alone")
	var editor := preload("res://scripts/ui/forge.gd").new()
	editor.design = honed.duplicate(true)
	editor._set_basis(honed)
	editor._load_cells(honed)
	editor.design.sharpness = 0.8
	var confirmed := []
	editor.done = func(item, cost): confirmed.append([item, cost])
	editor._take()
	t.eq(confirmed[0][1], -result.cost, "dulling refunds exactly the honing fee")
	t.eq(Arms.unpaid_materials(confirmed[0][0]), 0, "original paid basis restored")
	editor.free()

func test_smith_does_not_add_both_trade_ins_to_one_purchase() -> void:
	var a: Dictionary = Arms.buy(Arms.buy(Arms.empty(), "gladius").arms, "roundShield").arms
	var price := 100
	var pre := Arms.buy_design(a, Data.preset("dagger"), "", price)
	var quote := SmithScreen._purchase_quote(pre, price, a, 0)
	t.eq(quote.trade, Arms.sale_price(a.main), "best single credit")
	t.check(not quote.afford, "both credits would cover the item but one cannot")
	var shield := Arms.buy_design(a, Data.preset("roundShield"), "", price)
	t.eq(SmithScreen._purchase_quote(shield, price, a, 0).trade, 35, "shield can only replace offhand")

func test_paid_weapon_with_the_default_name_survives_rack_and_sale() -> void:
	var d: Dictionary = Arms.empty().main
	var editor := preload("res://scripts/ui/forge.gd").new()
	editor.design = d.duplicate(true)
	editor._set_basis(d)
	editor.purse = 500
	editor._load_cells(d)
	for i in range(17,22):
		editor.cells[Vector3i(0,i,0)] = ["steel","blunt",-1]
	var confirmed := []
	editor.done = func(item, cost): confirmed.append([item, cost])
	editor._take()
	editor.free()
	var weapon: Dictionary = confirmed[0][0]
	var paid: int = confirmed[0][1]
	t.check(paid > 0 and weapon.name == d.name, "charged while keeping original name")
	var a := Arms.sanitize(JSON.parse_string(JSON.stringify({"main":weapon})))
	t.check(not Arms.is_stick(a.main) and Arms.sale_price(a.main) > 0, "owned after reload")
	var shelf: Dictionary = Arms.fit_hands(a, Body.sanitize({"missing":["forearmR","forearmL"]})).arms
	t.eq(shelf.rack.size(), 1, "paid work goes on the rack")
	var sale := Arms.sell(a, "R")
	t.check(sale.has("cost") and -sale.cost <= paid, "eligible for bounded resale")
	var gallery := Arms.buy_design(Arms.empty(), d)
	t.check(not Arms.is_stick(gallery.arms.main), "even an identical paid gallery copy is owned")
	t.check(Arms.is_stick(Arms.sanitize(JSON.parse_string(JSON.stringify(Arms.empty()))).main), "old free stick stays free")

func test_permanent_arrows_charged_once_on_purchase_and_never_refunded() -> void:
	var plain := ForgeLib.build_from_ware("bow", [])
	var venom := ForgeLib.build_from_ware("bow", ["poisonArrows"])
	Save.new_rules(false)
	t.eq(Arms.design_price(venom), 56, "classic remains unchanged")
	Save.new_rules(true)
	Save.box_begin()
	t.eq(Arms.design_price(venom), 56, "arena has no fitting charge")
	Save.box_end()
	t.eq(Arms.design_price(plain), 56, "regular arrows stay affordable")
	var twists := {"poisonArrows":90, "fireArrows":80, "iceArrows":70}
	for twist in twists:
		var bow := ForgeLib.build_from_ware("bow", [twist])
		var price := Arms.design_price(bow)
		t.eq(price, 56 + int(twists[twist]), "two list-price arrows for " + str(twist))
		var buy := Arms.buy_design(Arms.empty(), bow, "", price)
		t.eq(buy.cost, price, "quoted and paid once")
		t.eq(Arms.buy_design(Arms.empty(), bow, "", 56).cost, price, "old preview cannot bypass new charge")
		var restored := Arms.sanitize(JSON.parse_string(JSON.stringify(buy.arms)))
		var trade := Arms.buy_design(restored, bow)
		var credit := Arms.sale_price(plain)
		t.eq(Arms.sell(restored, "R").got, credit, "resale of materials only")
		t.eq(trade.cost, 56 - credit, "same effect transfers once")
		var quote := SmithScreen._purchase_quote(trade, price, restored, 56 - credit)
		t.check(quote.afford and price - quote.trade == trade.cost, "gallery quote allows exact purse")
		t.eq(Arms.buy_design(restored, plain).cost, 56 - credit, "no fitting refund when traded for plain")
	Save.new_rules(false)

func test_reshape_arrow_fee_tracks_original_weapon_and_not_gallery_copy() -> void:
	Save.new_rules(true)
	var plain := ForgeLib.build_from_ware("bow", [])
	var venom := ForgeLib.build_from_ware("bow", ["poisonArrows"])
	var frost := ForgeLib.build_from_ware("bow", ["iceArrows"])
	var editor := preload("res://scripts/ui/forge.gd").new()
	var purchases := []
	editor.done = func(_item, cost): purchases.append(cost)
	editor.purse = 90
	for pair in [[plain, venom, 90], [venom, venom, 0], [venom, frost, 70], [venom, plain, 0]]:
		editor._set_basis(pair[0])
		editor.design = pair[1].duplicate(true)
		editor._load_cells(editor.design)
		t.eq(editor._price_now()[0], pair[2], "original fitting determines charge")
		editor._take()
		t.eq(purchases.back(), pair[2], "editor checkout matches price")
	editor._set_basis(plain)
	editor.design = venom.duplicate(true)
	editor._load_cells(venom)
	editor.purse = 89
	editor.cost_label = Label.new()
	editor._take()
	t.eq(purchases.size(), 4, "insufficient funds block installation")
	editor.cost_label.free()
	editor.free_build = true
	editor._take()
	t.eq(purchases.back(), 0, "training never pays")
	editor.free()
	Save.new_rules(false)
