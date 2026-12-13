extends Node
## Browsing does not turn the working model into the selected template.
var t
const Forge := preload("res://scripts/ui/forge.gd")
var tried: Dictionary

func _open(n := 4, small := false):
	var entries := []
	for i in n:
		var d := Data.preset(["axe", "mace", "gladius", "trident"][i % 4]).duplicate(true)
		d.name = "Test %d" % i
		entries.append(d)
	Save.set_value("forge_gallery", entries)
	var f := Forge.new()
	add_child(f)
	f.workshop = true
	f.free_build = true
	f.open(Data.preset("dagger"), 0, func(_d, _c): pass)
	f.set_anchors_preset(Control.PRESET_TOP_LEFT)
	f.size = Vector2(1066, 600) if small else Vector2(1600, 900)
	f.name_edit.text = "Pending edits"
	f._show_mode("gallery")
	return f

func try_from_forge(_bench, d, _who, _fight, _label) -> void:
	tried = d

func test_gallery_preview_filter_try_and_load() -> void:
	var f = _open()
	for i in 5:
		await get_tree().process_frame
	t.eq(f.library.grid.columns, 2, "two columns at 1600 x 900")
	t.eq(f.library.grid.get_child_count(), 4, "all saved designs shown")
	var previous: Dictionary = Forge.pinned
	var card: Button = f.library.grid.get_child(1)
	var picture := card.find_child("ModelPreview", true, false) as TextureRect
	t.check(picture != null and picture.get_meta("preview_key") == "weapon:" + str(f.gallery()[1].hash()), "thumbnail comes from the exact saved design")
	var pin: Button = card.get_node("Pin")
	pin.pressed.emit()
	t.check(pin.icon == null and pin.text == "Unpin", "the pinned state has a text action")
	t.check(card.get_global_rect().encloses(pin.get_global_rect()), "the longer Unpin label stays inside its card")
	pin.pressed.emit()
	Forge.pinned = previous
	var save: Button = f.find_child("LibrarySave", true, false)
	t.check(save.get_global_rect().end.y < f.layout.rule.global_position.y, "saving the draft remains in reach")
	f.library.select(1)
	t.eq(f._design_now().name, "Pending edits", "preview preserves the working name")
	t.eq(f._design_now().voxels.size(), Data.preset("dagger").voxels.size(), "preview preserves the working model")
	t.eq(f.undo_stack.size(), 0, "preview leaves no history")
	t.eq(f.vox_mi.multimesh.instance_count, Data.preset("mace").voxels.size(), "the saved design is visible")
	f.find_child("ForgeTry", true, false).pressed.emit()
	t.eq(tried.get("name", ""), "Test 1", "try uses the preview")
	f.library.set_filter("blade")
	t.eq(f.library.selected_design().name, "Test 2", "a filter selects a visible result")
	f._show_mode("cards")
	t.eq(f.vox_mi.multimesh.instance_count, Data.preset("dagger").voxels.size(), "leaving restores the draft")
	f._show_mode("gallery")
	f.find_child("LibraryLoad", true, false).pressed.emit()
	t.eq(f.mode, "voxels", "explicit load opens the editor")
	t.eq(f._design_now().name, "Test 2", "explicit load commits the choice")
	t.eq(f.undo_stack.size(), 1, "one undo restores the old shape")

func test_gallery_rename_copy_and_confirmed_removal() -> void:
	var f = _open()
	t.check(not f.library.rename_selected(" test 1 ") and not f.library.rename_selected("  "), "reject duplicate and empty names")
	t.check(f.library.rename_selected("  Sun  "), "rename template")
	f.library.duplicate_selected()
	t.eq(f.gallery().size(), 5, "one more template")
	t.eq(f.gallery()[0].name, "Sun 2", "unique name")
	t.eq(f.gallery()[1].name, "Sun", "retains the original")
	f.find_child("LibraryDelete", true, false).pressed.emit()
	t.eq(f.gallery().size(), 5, "wait for confirmation")
	f.get_node("LibraryDeleteDialog").confirmed.emit()
	t.eq(f.gallery().size(), 4, "remove the selected copy after confirmation")
	t.eq(f.gallery()[0].name, "Sun", "original remains")

func test_full_gallery_cannot_evict_a_design_by_copying() -> void:
	var f = _open(Forge.GALLERY_MAX, true)
	for i in 5:
		await get_tree().process_frame
	var before: Array = f.gallery().duplicate(true)
	f.library.duplicate_selected()
	t.eq(f.gallery(), before, "preserve all templates when full")
	t.check(f.find_child("LibraryDuplicate", true, false).disabled, "full capacity is visible")
	t.eq(f.library.grid.columns, 1, "readable single column on narrow screens")
	var first: Button = f.library.grid.get_child(0)
	var preview := first.find_child("ModelPreview", true, false) as TextureRect
	t.check(preview.size.y >= 60 and first.get_global_rect().encloses(preview.get_global_rect()), "compact model stays inside its card")
	t.check(f.layout.scroll.get_global_rect().grow(1).encloses(first.get_global_rect()), "first design in reach")
	t.check(f.get_global_rect().grow(1).encloses(f.layout.bottom.get_global_rect()), "footer fits at the largest UI scale")
