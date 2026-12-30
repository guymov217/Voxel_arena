extends Node
## The preset finish is drawn on existing plates. The colour layer must not
## redefine their material or overwrite a design painted at the bench.
const Finish := preload("res://scripts/fighter/armour_finish.gd")
var t

func test_each_stock_tile_keeps_its_material_and_position() -> void:
	for entry in Armory.SHOP:
		var id: String = entry[0]
		var piece: Dictionary = Data.armor[id]
		var original := piece.duplicate(true)
		var bare := ArmorStyle.base_color(id, piece, Color.WHITE)
		t.check(Finish.stock(id), id + " has a stock finish")
		for part in piece.parts:
			var cells: Array = piece.parts[part]
			var tiles := ArmorStyle.cells(id, piece, cells, bare)
			var tag := "%s on %s" % [id, part]
			t.eq(tiles.size(), cells.size(), tag + " has a colour per plate")
			t.eq(tiles, ArmorStyle.cells(id, piece, cells, bare), tag + " stays stable after re-equipping")
			var kind := VoxelPart.kind_of_material(piece.mat)
			var all_valid := true
			for tile in tiles:
				var surface: Color = tile[0]
				if tile[1] != kind or surface.a != 1.0 or surface != surface.clamp():
					all_valid = false
					break
			t.check(all_valid, tag + " preserves opacity and material")
		t.eq(piece, original, id + " did not change while being coloured")

func test_no_stock_finish_on_painted_or_cosmetic_pieces() -> void:
	var design := Armory.design_piece("forearms", "leather", 0.1, 0.9, false, false)
	var cells: Array = design.parts.forearmL
	cells[0].append(0x863f28)
	var id := Armory.design_id(design)
	t.check(not Finish.stock(id) and not Finish.stock("hat_straw"), "only stock armour is styled")
	var looks := ArmorStyle.cells(id, design, cells, Color.WHITE)
	var painted: Color = looks[0][0]
	t.check(painted.is_equal_approx(Color("863f28")), "paint at the bench stays the chosen colour")
	t.check((looks[1][0] as Color).is_equal_approx(Color.WHITE), "the neighbouring leather tile keeps its own finish")

func test_staggered_bronze_scales_are_mirrored_on_the_chest() -> void:
	var here := Vector3(0.01, 0.04, 0.14)
	var there := Vector3(-here.x, here.y, here.z)
	var a := Finish.plate("scaleMail", "torso", here, Color.WHITE, false, 6)
	var b := Finish.plate("scaleMail", "torso", there, Color.WHITE, false, 6)
	var below := Finish.plate("scaleMail", "torso", here - Vector3.UP * 0.062, Color.WHITE, false, 3)
	t.eq(a, b, "both sides have the same overlap")
	t.check(a != below, "successive rows offset the tips")
