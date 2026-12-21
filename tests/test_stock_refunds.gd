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
		editor.original_value = Arms.value(d)
		editor.unpaid_stock = Arms.unpaid_materials(d)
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
			t.eq(keeps[0][1],quote,"confirmed credit matches quote")
			t.check(-quote + Arms.sale_price(keeps[0][0]) <= purchase.cost,"salvage and resale cannot exceed purchase")
		editor.free()
