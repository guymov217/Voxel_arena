extends Node
## Check the live build, the headless paint data, the profile and network
## boundaries and the portrait pose. No screenshot fixtures required.
const Menu := preload("res://scripts/ui/menu.gd")
const Story := preload("res://scripts/game/campaign_story.gd")
const Finish := preload("res://scripts/fighter/personal_finish.gd")
const LOOK := ["weave_key", "ink_sun", "scar_claw", "face_ash", "etch_wing", "helm_laurel", "seal_eye"]
var t

func test_old_look_and_guest_awards() -> void:
	var menu := Menu.new()
	Save.data.look = {"v":2, "cloth":3, "face":14, "hair":5}
	var old := menu.look()
	t.eq(menu.look_armor(old), ["hair_braids", "face_clown"], "old appearance indices stay put")
	t.check(menu.look_locked("seal_eye"), "a fresh fighter has no trophy")
	Story.settle_guest({"won":true, "stage":4, "bout":4, "story":{}}, 1)
	t.check(not menu.look_locked("seal_eye") and menu.look_locked("seal_fang"), "guest earns only their trophy")
	Story.settle({"won":true, "stage":8, "bout":8, "story":{}}, 1, false, true)
	t.check(not menu.look_locked("seal_fang"), "single player earns the matching trophy")
	var full := []
	for slot in Menu.LOOK_SLOTS:
		full.append(Menu.LOOK_SLOTS[slot][1])
	var sanitized := menu.peer_look(Net.sanitize_loadout({"look":full, "cloth":3}))
	t.eq(sanitized.armor, full, "even a fully dressed guest keeps the final trophy slot")
	t.eq(sanitized.color, Menu.CLOTH[3], "campaign keeps guest dye")
	t.eq(menu.peer_look(Net.sanitize_loadout({"cloth":100})).color, null, "invalid dye ignored")
	var appearance := menu.peer_look({"look": LOOK + ["helmet", "seal_invented", 9]})
	t.eq(appearance.armor, LOOK, "only allowed cosmetic ids cross the peer boundary")
	t.eq(Finish.read(appearance.armor, 3), {"party":3, "weave":1, "ink":3, "scar":1, "etch":2, "helm":3, "seal":1}, "remote style")
	t.eq(Finish.read(["", "seal_invented"], 11), {}, "invalid ids are inert")
	menu.free()

func test_seals_survive_a_new_run_and_match_the_boss_list() -> void:
	Save.data.coop_profiles = {"345":{"personal_story":{"trophies":{"12":{"count":1}}}}}
	Save.data.personal_story = {"trophies":{"32":{"count":1}}}
	Story.import_seals()
	Save.data.erase("personal_story")
	Save.data.erase("coop_profiles")
	for i in range(1, Finish.TROPHIES.size()):
		var bout := i * 4
		t.check(Ladder.bout(bout).foes[0].boss, "real boss %d" % bout)
		t.eq(Story.seal_earned(bout), bout in [12, 32], "only earned trophies carry forward")
		t.eq(Finish.SEALS.find(Finish.SEALS[i]), i, "unique emblem for boss %d" % bout)

func test_finish_preserves_the_body_and_shield() -> void:
	var prev := Physique.forced
	Physique.forced = "human"
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var kit := {"main":"gladius", "off":"roundShield", "armor":["helmet", "cape"]}
	var base := w.fighter(Vector3.ZERO, 0, kit, {"skin":0xc68e5e})
	var dressed := kit.duplicate(true)
	dressed.armor.append_array(LOOK)
	var painted := w.fighter(Vector3(3,0,0), 0, dressed, {"skin":0xc68e5e, "party_mark":2})
	var again := w.fighter(Vector3(6,0,0), 0, kit, {"skin":0xc68e5e})
	t.eq(painted.head.fine.look.skin, base.head.fine.look.skin, "ash paint on the cheek never tints the whole face")
	for name_ in ["torso", "upperArmR", "upperArmL", "thighR", "thighL"]:
		var a: VoxelPart = base.by_name[name_]
		var b: VoxelPart = painted.by_name[name_]
		var c: VoxelPart = again.by_name[name_]
		t.check(a.fine.own != b.fine.own, name_ + " shows its own pigment")
		t.check(a.fine.own == c.fine.own, name_ + " unmodified shared layout")
		t.check(a.mass == b.mass and a.alive == b.alive and a.bone == b.bone and a.organ == b.organ and a.kinds == b.kinds and a.fine.code == b.fine.code, name_ + " same damage and mass")
		t.eq(a.fine.par, b.fine.par, name_ + " same owner per cell")
	var a: Weapon = base.weapons.L
	var b: Weapon = painted.weapons.L
	t.check(a._engraved.is_empty() and b._engraved.size() > 8, "shield engraved only when selected")
	t.check(a.vox == b.vox and a.inertia == b.inertia and a.mass == b.mass and a.grip_main == b.grip_main, "shield design and physics unchanged")
	if not b._engraved.is_empty():
		var i: int = b._engraved.keys()[0]
		t.check(a._vcolor(i) != b._vcolor(i), "engraving affects the rendered colour")
		a.remove_voxels([i])
		b.remove_voxels([i])
		t.check(a.alive == b.alive and a.mass == b.mass, "same chip and mass after impact")
	var ad: Dictionary = painted.head.get_meta("armor")[0]
	t.check(ad.has("shell"), "detailed helm retains a continuous shell")
	t.check(base.torso.get_meta("armor")[0].cols != painted.torso.get_meta("armor")[0].cols, "cape uses chosen weave")
	Physique.forced = prev
	w.queue_free()

func _hand(f: Fighter, side: String) -> Vector3:
	var fore: VoxelPart = f.arm[side].fore
	return fore.draw_turn * fore.global_transform * f.hand_point

func test_champion_uses_the_actual_kit_and_custom_grips() -> void:
	var stage := Match.new()
	add_child(stage)
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	menu.backdrop = stage
	menu.screen = "main"
	menu._dress_hero()
	t.check(stage.hero.weapons.R.vox == Data.preset("gladius").voxels, "showcase fallback")
	Save.data.campaign_mode = "legionary"
	Save.data.stage = 9
	Save.data.armor_worn = ["helmet","greaves"]
	var custom := ForgeLib.simple_weapon({"shape":"sword","twoHanded":true,"blade":17,"width":2,"handle":13,"name":"Dawn"})
	Save.data.arms = {"main":custom, "wear":{"R":[0]}}
	var original: Dictionary = Save.data.arms.duplicate(true)
	menu._dress_hero()
	var f: Fighter = stage.hero
	var w: Weapon = f.weapons.R
	t.check(w.vox == custom.voxels and f.two_handed and w.alive[0] == 0, "actual forged blade with its wear")
	t.check(f.head.get_meta("armor", []).any(func(ad): return ad.id == "helmet"), "his campaign helmet")
	var rig := f.torso.global_transform
	var err := 0.0
	for i in 90:
		f._seat_drawing(false, 1.0/24.0)
		var at := w.draw_turn * w.global_transform
		err = maxf(err, (at * w.grip_main).distance_to(_hand(f, "R")))
		err = maxf(err, (at * w.grip_off).distance_to(_hand(f, "L")))
	t.check(err < 0.0001 and rig == f.torso.global_transform, "both grips stay seated without moving physics %f" % err)
	t.eq(Save.data.arms, original, "preview does not change inventory")
	Save.data.arms = {"main":Data.preset("flail"), "off":Data.preset("scutum")}
	menu._dress_hero()
	t.check(stage.hero.weapons.L.is_shield, "off-hand gear")
	for b in stage.hero.weapons.R.bodies():
		t.check(b.freeze and b.collision_layer == 0 and b.collision_mask == 0 and stage._is_hero_body(b), "all portrait chain bodies are isolated")
	menu.screen = "gladiator"
	menu.preview_gear = true
	menu._dress_hero()
	t.check(not stage.hero.weapons.R and stage.hero.weapons.L.is_shield, "editor sample gear")
	t.eq(Save.data.arms.off.voxels, Data.preset("scutum").voxels, "sample shield never replaces inventory")
	menu.backdrop = null
	menu.queue_free()
	stage.queue_free()

func test_style_picker_saves_choices_and_sends_only_finished_pigments() -> void:
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.size = Vector2i(1066, 600)
	add_child(vp)
	var menu := Menu.new()
	menu.backdrop_off = true
	Save.data.victory_seals = 2
	vp.add_child(menu)
	menu.show_screen("gladiator")
	var editor = menu.panel.find_child("PortraitEditor", true, false)
	editor._show_group(4)
	var selected := {"etch":2, "helm":3, "weave":2, "ink":1, "healed":1, "seal":2}
	for key in selected:
		var ob: OptionButton = editor.find_child("LookPick_" + key, true, false)
		if key == "seal":
			t.check(ob.is_item_disabled(1) and not ob.is_item_disabled(2), "only earned trophies are available")
		ob.select(selected[key])
		ob.item_selected.emit(selected[key])
		t.eq(menu.preview_gear, key in ["etch", "helm"], "temporary gear shown only for engraving")
		t.eq(menu.look()[key], selected[key], "persists choice " + key)
	t.eq(Net.my_loadout.look, menu.look_armor(menu.look()), "host sees all six choices")
	t.check(not Net.my_loadout.gear.has("helmet"), "preview helmet is never equipped")
	menu.show_screen("main")
	menu.show_screen("gladiator")
	for key in selected:
		var ob: OptionButton = menu.panel.find_child("LookPick_" + key, true, false)
		t.eq(ob.selected, selected[key], "visible after reopening " + key)
	vp.queue_free()
	await get_tree().process_frame
