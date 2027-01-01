extends Node
## The metal sounds (the owner, #445: the first clashes rang like bells; "build the new sounds into the game to fit every situation and weapon they were made for"): that the files are there and are
## short and rough (a clash, not a ring), which of them a touch of steel is (ClashSound), that every weapon the game has is the sound of its own kind, that a weapon's touch at its hilt or its tip or its
## flat is told from one at its middle, that only steel on steel rings (a haft, a board, a leather cap do not), what a blow on armour and a blade skidding off a plate sound as, that two weapons held against
## each other and dragged are one drag, and that the guests are told of the same sounds the host hears.

var t

## What each of the game's weapons is as a sound.
const PRESET_CLASS := {"gladius": "sword", "longsword": "great", "axe": "axe", "mace": "blunt", "spear": "spear", "warhammer": "blunt", "hammer": "blunt", "dagger": "dagger", "zweihander": "great",
		"falx": "great", "roundShield": "shield", "scutum": "shield", "executionerAxe": "axe", "twoPersonSword": "great", "flail": "blunt", "trident": "spear"}
## The longest each sound may be (s): a clash is over in half a second; a drag, a slide and the ring of an anvil are the ones that last.
const LONGEST := {"anvil": 3.2, "bind_drag": 2.2, "slide_shing": 1.3, "tips_ting": 1.3}

func _weapon(w: Node, preset: String) -> Weapon:
	var a := Weapon.new()
	w.add_child(a)
	a.setup(Data.preset(preset).duplicate(true))
	return a

## The first box of the weapon of one of these materials and types (a steel blade's edge, a wooden haft).
func _box(a: Weapon, mats: Array, types: Array) -> Dictionary:
	for i in a.vox.size():
		var b: Dictionary = a.box_of[i]
		if not b.is_empty() and mats.has(String(b.mat)) and types.has(String(b.type)):
			return b
	return {}

func _side(cls: String, zone := 0.5, type := "edge", mat := "steel") -> Dictionary:
	return ClashSound.side(cls, mat, zone, type)

func test_every_sound_has_its_three_takes() -> void:
	var missing := []
	for key in ClashSound.KEYS:
		for i in range(1, 4):
			if not FileAccess.file_exists("res://art/audio/clash/%s_%d.ogg" % [key, i]):
				missing.append("%s_%d" % [key, i])
	t.check(missing.is_empty(), "all %d sounds have their three takes (missing: %s)" % [ClashSound.KEYS.size(), str(missing)])

func test_the_sounds_load_and_are_short() -> void:
	var bad := []
	for key in ClashSound.KEYS:
		var takes: Array = Sfx._clash_takes(key)
		if takes.size() != 3:
			bad.append("%s has %d takes" % [key, takes.size()])
			continue
		for st in takes:
			var len_s: float = (st as AudioStream).get_length()
			if len_s < 0.1 or len_s > float(LONGEST.get(key, 1.0)):
				bad.append("%s is %.2f s" % [key, len_s])
	t.check(bad.is_empty(), "every take loads, over a tenth of a second and no longer than a clash is (%s)" % str(bad.slice(0, 4)))

func test_each_weapon_is_the_sound_of_its_kind() -> void:
	var w := TestWorld.new()
	add_child(w)
	var bad := []
	for p in PRESET_CLASS:
		var a := _weapon(w, p)
		if a.sound_class() != PRESET_CLASS[p]:
			bad.append("%s is %s, not %s" % [p, a.sound_class(), PRESET_CLASS[p]])
	t.check(bad.is_empty(), "every weapon is the sound of its kind (%s)" % str(bad))
	w.queue_free()

func test_two_weapons_meeting_are_told_apart() -> void:
	t.eq(ClashSound.for_clash(_side("sword"), _side("sword"), 6.0), "sword_sword", "two blades met")
	t.eq(ClashSound.for_clash(_side("sword"), _side("sword"), 20.0), "sword_sword_hard", "hard")
	t.eq(ClashSound.for_clash(_side("sword"), _side("sword"), 1.6), "parry_light", "a tap of a parry")
	t.eq(ClashSound.for_clash(_side("sword", 0.1), _side("sword", 0.6), 6.0), "sword_hilt", "at the hilt of one")
	t.eq(ClashSound.for_clash(_side("sword", 0.6), _side("sword", 0.2), 6.0), "sword_hilt", "and of the other")
	t.eq(ClashSound.for_clash(_side("sword", 0.95), _side("sword", 0.9), 6.0), "tips_ting", "tip to tip")
	t.eq(ClashSound.for_clash(_side("sword", 0.95), _side("sword", 0.5), 6.0), "sword_sword", "one tip on a middle is a plain clash")
	t.eq(ClashSound.for_clash(_side("sword", 0.5, "blunt"), _side("sword", 0.5, "blunt"), 6.0), "flat_slap", "the flats together")
	t.eq(ClashSound.for_clash(_side("sword", 0.5, "blunt"), _side("sword", 0.5, "edge"), 6.0), "sword_sword", "a flat on an edge is a clash")
	t.eq(ClashSound.for_clash(_side("great"), _side("great"), 6.0), "great_great", "two-handers")
	t.eq(ClashSound.for_clash(_side("great"), _side("sword"), 6.0), "great_sword", "a two-hander on a sword")
	t.eq(ClashSound.for_clash(_side("sword"), _side("dagger"), 6.0), "dagger", "a dagger")
	t.eq(ClashSound.for_clash(_side("dagger"), _side("great"), 6.0), "dagger", "a dagger on a two-hander")
	t.eq(ClashSound.for_clash(_side("axe"), _side("sword"), 6.0), "axe_sword", "an axe on a sword")
	t.eq(ClashSound.for_clash(_side("blunt"), _side("sword"), 6.0), "axe_sword", "a mace on a sword (the weight of a head on a blade)")
	t.eq(ClashSound.for_clash(_side("blunt"), _side("blunt"), 6.0), "blunt_plate", "two maces")
	t.eq(ClashSound.for_clash(_side("spear"), _side("sword"), 6.0), "spear_sword", "a spearhead on a sword")
	t.eq(ClashSound.for_clash(_side("sword"), _side("shield"), 6.0), "sword_boss", "a blade on a shield's iron")
	t.eq(ClashSound.for_clash(_side("shield"), _side("axe"), 6.0), "axe_shield", "an axe on a shield's iron")
	t.eq(ClashSound.for_clash(_side("great"), _side("shield"), 6.0), "axe_shield", "a two-hander on a shield's iron")
	t.eq(ClashSound.for_clash(_side("blunt"), _side("shield"), 6.0), "blunt_plate", "a mace on a shield's iron")
	t.eq(ClashSound.for_clash(_side("shield"), _side("shield"), 6.0), "shield_shield", "two shields")
	# only steel on steel rings
	t.eq(ClashSound.for_clash(_side("sword", 0.5, "grip", "wood"), _side("sword"), 6.0), "", "a haft on a blade does not ring")
	t.eq(ClashSound.for_clash(_side("sword", 0.5, "edge", "steel"), _side("shield", 0.5, "blunt", "wood"), 6.0), "", "nor a blade on a shield's board")
	t.eq(ClashSound.for_clash(_side("sword", 0.5, "edge", "stone"), _side("sword", 0.5, "edge", "lead"), 6.0), "", "nor stone on lead")
	for mat in ["steel", "iron", "bronze", "gold"]:
		t.check(ClashSound.is_metal(mat), "%s rings" % mat)
	for mat in ["wood", "leather", "stone", "bone", "lead", "rubber", "fish", "ice", "feather"]:
		t.check(not ClashSound.is_metal(mat), "%s does not" % mat)

func test_the_weapons_themselves_are_what_decides() -> void:
	var w := TestWorld.new()
	add_child(w)
	var sw := _weapon(w, "gladius")
	var sw2 := _weapon(w, "gladius")
	var axe := _weapon(w, "axe")
	var mace := _weapon(w, "mace")
	var spear := _weapon(w, "spear")
	var shield := _weapon(w, "roundShield")
	var dagger := _weapon(w, "dagger")
	var great := _weapon(w, "zweihander")
	var long := _weapon(w, "longsword")
	var p := Vector3.ZERO
	var edge := _box(sw, ["steel"], ["edge"])
	var edge2 := _box(sw2, ["steel"], ["edge"])
	t.check(not edge.is_empty(), "a gladius has a steel edge")
	var k := Combat._clash_key(sw, sw2, edge, edge2, p, 6.0)
	t.check(["sword_sword", "sword_hilt", "tips_ting"].has(k), "two gladii on their edges are a clash of blades (%s)" % k)
	t.eq(Combat._clash_key(sw, sw2, _box(sw, ["wood", "leather"], ["grip"]), edge2, p, 6.0), "", "a gladius's grip on a blade is not steel")
	t.eq(Combat._clash_key(axe, sw, _box(axe, ["steel", "iron"], ["edge", "blunt"]), edge, p, 6.0), "axe_sword", "an axe's head on a gladius")
	t.eq(Combat._clash_key(mace, sw, _box(mace, ["iron", "steel"], ["blunt", "point"]), edge, p, 6.0), "axe_sword", "a mace on a gladius")
	t.eq(Combat._clash_key(spear, sw, _box(spear, ["steel"], ["edge", "point"]), edge, p, 6.0), "spear_sword", "a spear's head on a gladius")
	t.eq(Combat._clash_key(spear, sw, _box(spear, ["wood"], ["blunt", "grip"]), edge, p, 6.0), "", "its shaft does not ring")
	t.eq(Combat._clash_key(dagger, sw, _box(dagger, ["steel"], ["edge"]), edge, p, 6.0), "dagger", "a dagger on a gladius")
	t.eq(Combat._clash_key(great, long, _box(great, ["steel"], ["edge"]), _box(long, ["steel"], ["edge"]), p, 6.0), "great_great", "a greatsword on a longsword")
	t.eq(Combat._clash_key(sw, shield, edge, _box(shield, ["iron", "bronze"], ["blunt"]), p, 6.0), "sword_boss", "a gladius on a shield's iron")
	t.eq(Combat._clash_key(sw, shield, edge, _box(shield, ["wood"], ["blunt"]), p, 6.0), "", "and on its board")
	w.queue_free()

func test_a_blow_on_armour_rings_as_the_plate_it_hit() -> void:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var f: Fighter = w.fighter(Vector3.ZERO, 0.0, {"main": "gladius"}, {"name": "A", "slot": 0})
	var sw := _weapon(w, "gladius")
	var mace := _weapon(w, "mace")
	var steel := String(_box(sw, ["steel"], ["edge"]).get("mat", "steel"))
	var iron := String(_box(mace, ["iron"], ["blunt"]).get("mat", "iron"))
	var kinds := func(h: Dictionary) -> Array:
		return Match.hit_sounds(h).map(func(s): return s[0])
	var blow := func(weapon, mat: String, part, res: Dictionary) -> Dictionary:
		return {"J": 20.0, "type": "edge", "mat": mat, "weapon": weapon, "part": part, "res": res}
	var plate := {"armor": true, "armor_mat": "iron"}
	t.check(kinds.call(blow.call(sw, steel, f.head, plate)).has("clash_sword_helm"), "a blade on a helmet: %s" % str(kinds.call(blow.call(sw, steel, f.head, plate))))
	t.check(kinds.call(blow.call(sw, steel, f.torso, plate)).has("clash_sword_plate"), "on a breastplate: %s" % str(kinds.call(blow.call(sw, steel, f.torso, plate))))
	var fore: VoxelPart = f.by_name.get("forearmL", f.torso)
	t.check(kinds.call(blow.call(sw, steel, fore, plate)).has("clash_sword_limb"), "on a bracer: %s" % str(kinds.call(blow.call(sw, steel, fore, plate))))
	t.check(kinds.call(blow.call(mace, iron, f.head, plate)).has("clash_blunt_plate"), "a mace on a helmet is the weight of it: %s" % str(kinds.call(blow.call(mace, iron, f.head, plate))))
	t.check(not kinds.call(blow.call(sw, steel, f.head, plate)).has("clang"), "and no clang made on the fly over it")
	var leather := {"armor": true, "armor_mat": "leather"}
	t.check(kinds.call(blow.call(sw, steel, f.head, leather)).has("clang") and not kinds.call(blow.call(sw, steel, f.head, leather)).has("clash_sword_helm"), "a leather cap does not ring")
	t.check(kinds.call(blow.call(sw, "wood", f.head, plate)).has("clang"), "nor does a weapon's wooden part on a plate")
	t.check(kinds.call(blow.call(null, "", f.head, plate)).has("clang"), "a fist on a plate is the old ring")
	var skid := {"armor": true, "armor_mat": "iron", "glance": 0.8}
	t.check(kinds.call(blow.call(sw, steel, f.torso, skid)) == ["clash_slide_shing"], "a blade skidding off an iron plate is the shing: %s" % str(kinds.call(blow.call(sw, steel, f.torso, skid))))
	var skid_leather := {"armor": true, "armor_mat": "leather", "glance": 0.8}
	t.check(kinds.call(blow.call(sw, steel, f.torso, skid_leather)) == ["scrape"], "off leather, a scrape")
	# Talos is bronze all through: every blow of metal on him rings
	var talos: Fighter = w.fighter(Vector3(4, 0, 0), 0.0, {"main": ""}, {"name": "T", "slot": 1})
	talos.mods["look"] = "talos"
	var hit_talos: Dictionary = blow.call(sw, steel, talos.torso, {})
	hit_talos["char"] = talos
	t.check(kinds.call(hit_talos).has("clash_sword_plate"), "a blade on Talos: %s" % str(kinds.call(hit_talos)))
	w.queue_free()

func test_a_blow_a_held_shield_takes() -> void:
	t.eq(ClashSound.for_block("iron", "edge", 1.7, 0.85), "sword_boss", "a blade on a shield's iron")
	t.eq(ClashSound.for_block("bronze", "edge", 1.7, 0.75), "sword_boss", "a gladius's on a bronze rim")
	t.eq(ClashSound.for_block("bronze", "edge", 4.0, 0.75), "axe_shield", "a two-hander's (4 kg) on a bronze rim is the weight of an axe's")
	t.eq(ClashSound.for_block("iron", "point", 0.9, 0.85), "sword_boss", "a spear's point on iron")
	t.eq(ClashSound.for_block("iron", "blunt", 3.0, 0.85), "blunt_plate", "a mace's")
	t.eq(ClashSound.for_block("iron", "blunt", 1.7, 0.85), "sword_boss", "the flat of a gladius, its pommel: a sword's")
	t.eq(ClashSound.for_block("wood", "edge", 1.7, 0.85), "", "a board does not ring")
	t.eq(ClashSound.for_block("iron", "edge", 1.7, 0.35), "", "nor does a soft thing on iron")

func test_a_drag_is_one_sound_in_a_run_of_soft_touches() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	var heard := []
	var touch := func(J: float, pair := "7:9") -> void:
		m._on_clang({"p": Vector3.ZERO, "J": J, "v": 1.0, "key": "sword_sword", "pair": pair})
		heard.append(m.last_clash)
	for i in 4:
		touch.call(2.0)
		m.combat.time += 0.1
	t.check(heard == ["sword_sword", "sword_sword", "sword_sword", "bind_drag"], "four soft touches 0.1 s apart are three clashes and the drag (%s)" % str(heard))
	heard.clear()
	for i in 4:
		touch.call(2.0 if i != 2 else 9.0)
		m.combat.time += 0.1
	t.check(not heard.has("bind_drag"), "a hard clash in the run is a blow, not a drag (%s)" % str(heard))
	heard.clear()
	for i in 4:
		touch.call(2.0)
		m.combat.time += 0.5
	t.check(not heard.has("bind_drag"), "touches half a second apart are not held together (%s)" % str(heard))
	heard.clear()
	for i in 4:
		touch.call(2.0, "7:9" if i % 2 == 0 else "3:4")
		m.combat.time += 0.1
	t.check(not heard.has("bind_drag"), "nor are the touches of two pairs (%s)" % str(heard))
	m._on_clang({"p": Vector3.ZERO, "J": 5.0, "v": 1.0})
	t.eq(m.last_clash, "", "a clash that is not steel on steel is the clang made on the fly")
	m.queue_free()

func test_the_guests_are_told_only_of_sounds_there_are() -> void:
	t.check(ClashSound.is_kind("clash_sword_helm"), "a clash kind is one")
	t.check(not ClashSound.is_kind("clash_nothing") and not ClashSound.is_kind("clang") and not ClashSound.is_kind("sword_helm") and not ClashSound.is_kind(""), "what is not is not")
	for key in ClashSound.KEYS:
		t.check(ClashSound.is_kind(ClashSound.kind_of(key)), "%s survives its kind" % key)

# Capture the host's FX packets without opening a network socket.
class FxWire extends MultiplayerAPIExtension:
	var peer := OfflineMultiplayerPeer.new()
	var packets := []
	func _get_multiplayer_peer() -> MultiplayerPeer:
		return peer
	func _rpc(_peer: int, _object: Object, _method: StringName, args: Array) -> Error:
		if args.size() == 2 and args[0] == "fx":
			packets.append(args[1])
		return OK

class FeedbackMatch extends Match:
	var splashes := 0
	var heard := []
	var calls := []
	var wear := {}
	func hit_fx(_p: Vector3, _dir: Vector3, _J: float, _type: String, _severed := false, _artery := false, _victim = null, _opened := -1, _attacker_team := -1, _knockout := false) -> void:
		splashes += 1
	func sfx(kind: String, _at: Vector3, _gain := 1.0) -> void:
		heard.append(kind)
	func say(f, _kind: String, _gain := 1.0, event := "") -> void:
		calls.append([f, event])
	func _send_weapon_vox(w: Weapon, idx: Array) -> void:
		wear[w] = idx.size()

func _feedback_blow(m: FeedbackMatch, contact: Dictionary, wire: FxWire) -> Dictionary:
	var transport := Net.transport
	get_tree().set_multiplayer(wire, Net.get_path())
	Net.transport = "test"
	var h := m.combat._blow(contact)
	if not h.is_empty():
		m.combat.hit.emit(h)
	Net.transport = transport
	get_tree().set_multiplayer(null, Net.get_path())
	return h

func _guest_replay(m: FeedbackMatch, wire: FxWire) -> void:
	m.role = "guest"
	m.my_hit = {}
	m.splashes = 0
	m.heard.clear()
	for packet in wire.packets:
		m.guest_message("fx", packet)
	wire.packets.clear()
	m.role = "host"

func test_shield_stops_body_feedback_for_host_and_guest() -> void:
	var m := FeedbackMatch.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "role": "host", "seed": 3, "decrees": [], "hazards": []})
	var e = m.spawn_fighter({"kind": "npc", "team": Match.ENEMY_TEAM, "name": "Guard", "pos": Vector3(0, 0, 1), "loadout": {"main": "", "off": "roundShield"}})
	var f: Fighter = e.f
	f.story_block_active = true
	f.configure_evolution_skills({"shield_breath": 1})
	f.evo_skills.shield_hand = "L"
	f.stamina = 50.0
	var shield: Weapon = f.weapons.L
	var start := shield.alive_count()
	var sword: Weapon = m.me.f.weapons.R
	var blade_start := sword.alive_count()
	var p := shield.global_transform * shield.local_box().get_center()
	sword.linear_velocity = Vector3.RIGHT * 14.0
	m.combat.chip_mult = 5.0
	var contact := {"vic": f.arm.L.fore, "att": sword, "J": 40.0, "type": "edge", "mat": "steel", "box": _box(sword, ["steel"], ["edge"]), "p": p}
	var wire := FxWire.new()
	# Mark the attacker remote so the host also sends his guest camera cue.
	m.me.kind = "remote"
	var h := _feedback_blow(m, contact, wire)
	t.check(h.get("res", {}).get("blocked", false) and h.res.dmg == 0 and h.res.removed.is_empty(), "shield stopped a real Combat blow")
	t.check(f.story_blocks == 1 and f.stamina > 50.0, "blocking still counts for guard lessons and shield breath")
	t.check(shield.alive_count() < start and m.wear.get(shield, 0) == start - shield.alive_count(), "shield still chips and sends the lost voxels")
	t.check(sword.alive_count() < blade_start and m.wear.get(sword, 0) == blade_start - sword.alive_count(), "the attacking blade still sends its own lost voxels")
	t.check(m.my_hit.get("f") == f and m.spectacle.get_favor(m.me.f) > 0 and h.get("J", 0.0) > 18.0, "camera, crowd and original impact survive")
	t.check(m.splashes == 0 and m.heard.is_empty(), "no blood or flesh sounds behind the shield")
	t.eq(m.calls, [[m.me.f, "effort"]], "the attacker made an effort, the defender was not hurt")
	_guest_replay(m, wire)
	t.check(m.my_hit.get("f") == f, "the remote attacker's camera still tracks the block")
	t.eq(m.splashes, 0, "the guest sees no blood behind the shield")
	t.eq(m.heard, [ClashSound.kind_of(m.last_clash) if m.last_clash != "" else "clang"], "the guest hears just the shield clash")

	# The next, unguarded contact still draws blood, with its sound and voice.
	f.release("L")
	m.time += 3.0
	m.combat.time += 3.0
	m.splashes = 0
	m.heard.clear()
	m.calls.clear()
	sword.linear_velocity = Vector3.RIGHT * 14.0
	contact.vic = f.torso
	contact.p = f.torso.global_position
	contact.box = _box(sword, ["steel"], ["edge"])
	var direct := _feedback_blow(m, contact, wire)
	t.check(direct.get("res", {}).get("dmg", 0.0) > 0 and m.splashes == 1 and not m.heard.is_empty(), "unguarded hit draws blood and plays a body sound")
	t.check(m.calls.any(func(call): return call[0] == f), "unguarded hit still hurts the defender")
	var body_sound := m.heard.duplicate()
	_guest_replay(m, wire)
	t.check(m.splashes == 1 and m.heard == body_sound, "guest receives the same unguarded hit")
	m.queue_free()

func test_blocked_stone_keeps_its_own_sounds() -> void:
	var sounds := Match.hit_sounds({"J": 14.0, "res": {"blocked": true, "stone": true, "stone_broke": true}})
	t.eq(sounds.map(func(s): return s[0]), ["clang", "crunch"], "the blocked flag on stone does not mute stone")
