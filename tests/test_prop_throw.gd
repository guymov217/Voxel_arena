extends Node
## A thing of the arena's he has picked up is what F throws (the owner: "when a player picks up one of the things we added to the map and wants to throw it, he throws the weapon instead of it"). The
## right hand throws first, and a man with a sword in it and the thing taken up in the left (the shield put down for it) threw the sword; now the thing goes first, whichever hand holds it, and the
## left button's tap while F is held still picks the other hand.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## A man with a gladius in the right hand and `kind` (a thing of MapProps) taken up in the left, the shield let go of for it, standing on an open sand.
func _armed_with(kind: String) -> Array:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 5, "decrees": [], "hazards": [], "loadout": {"main": "gladius", "off": "roundShield"}})
	await _steps(20)
	var f: Fighter = m.me.f
	f.stamina = 100.0
	var shield = f.release("L")
	if shield != null:
		m.combat.loose_weapons.erase(shield)
		shield.queue_free()
	var w: Weapon = m.spawn_loose_weapon(MapProps.design(kind), f.hand_world("L") + Vector3(0, 0.1, 0))
	await _steps(2)
	var took := f.pick_up("L", w, true)
	await _steps(10)
	return [m, f, w, took]

func test_the_thing_picked_up_is_thrown_before_the_weapon() -> void:
	for kind in ["amphora", "stool", "chunk", "censer", "wheel", "pitchfork"]:
		var got: Array = await _armed_with(kind)
		var m: Match = got[0]
		var f: Fighter = got[1]
		var w: Weapon = got[2]
		t.check(bool(got[3]) and f.weapons.L == w and f.weapons.R != null, "%s: taken up in the left hand, the gladius in the right" % kind)
		t.check(f.throw_hand(false) == "L" and Social.throw_side(f, {}) == "L", "%s: F throws the left hand's, the thing (%s)" % [kind, f.throw_hand(false)])
		t.check(f.throw_hand(true) == "R" and Social.throw_side(f, {"throwOther": true}) == "R", "%s: the tap of the left button picks the sword" % kind)
		# And the throw itself: the thing leaves the hand, the sword stays in the other.
		var sword: Weapon = f.weapons.R
		m.social._throw(m.me, {"throw": true, "throwPower": 0.9, "look": {"yaw": f.yaw, "pitch": 0.15}})
		await _steps(30)
		t.check(f.weapons.L == null and f.weapons.R == sword and w.holder == null, "%s: the thing is thrown (left hand empty: %s) and the sword is still held (%s)" % [kind, str(f.weapons.L == null), str(f.weapons.R == sword)])
		t.check(w.linear_velocity.length() > 1.0 or w.global_position.distance_to(f.torso.global_position) > 1.0, "%s: and it flies (%.1f m/s, %.1f m off)" % [kind, w.linear_velocity.length(), w.global_position.distance_to(f.torso.global_position)])
		m.queue_free()
		await _steps(2)

## No thing in a hand, nothing is changed: the right hand's weapon first, the shield once the main hand is empty.
func test_with_no_thing_in_the_hands_the_weapon_is_thrown_as_before() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 5, "decrees": [], "hazards": [], "loadout": {"main": "gladius", "off": "roundShield"}})
	await _steps(20)
	var f: Fighter = m.me.f
	t.check(f.throw_hand(false) == "R" and Social.throw_side(f, {}) == "R", "sword and shield: the sword is thrown")
	t.check(f.throw_hand(true) == "L", "the tap of the left button picks the shield")
	var sword = f.release("R")
	if sword != null:
		m.combat.loose_weapons.erase(sword)
		sword.queue_free()
	t.check(f.throw_hand(false) == "L", "the main hand empty: the shield")
	# (A shield taken into the right hand, the left empty: the right's is thrown, as it was; skipped as a shield, F threw nothing.)
	var held = f.release("L")
	if held != null:
		m.combat.loose_weapons.erase(held)
		held.queue_free()
	f.equip("R", Data.preset("roundShield"))
	await _steps(2)
	t.check(f.weapons.R != null and f.weapons.R.is_shield and f.weapons.L == null and f.throw_hand(false) == "R" and Social.throw_side(f, {}) == "R", "a shield alone in the right hand: the right's is thrown")
	m.queue_free()
	await _steps(2)

## Two things, one in each hand: the right hand's first, as any pair.
func test_two_things_one_in_each_hand_the_right_is_first() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 5, "decrees": [], "hazards": [], "loadout": {"main": "", "off": ""}})
	await _steps(20)
	var f: Fighter = m.me.f
	for side in ["R", "L"]:
		var w: Weapon = m.spawn_loose_weapon(MapProps.design("amphora" if side == "R" else "stool"), f.hand_world(side) + Vector3(0, 0.1, 0))
		await _steps(2)
		f.pick_up(side, w, true)
		await _steps(5)
	t.check(f.weapons.R != null and f.weapons.L != null and f.throw_hand(false) == "R" and f.throw_hand(true) == "L", "an amphora in the right, a stool in the left: the right first, the tap picks the left")
	m.queue_free()
	await _steps(2)
