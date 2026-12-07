extends Node
## A blow of a held edge or crushing weapon is held to the share of the most a blow can do that the hand's effort gives (the owner: "the moment a player takes the greatsword the campaign is too easy: he swings it
## fast and strong, and every monster dies at once", "the fix must hold for every weapon, so that the game is balanced"): a Big Lion's head dies in 8 blows of a greatsword, a longsword or an executioner's axe from
## 7 m/s of the hand and in 17 of a gladius at 6 (the blows' ceilings are reached by a heavy or a long weapon at the effort where a gladius is far under them). Fighter.EFFORT_FULL, EFFORT_MIN: the ceiling of a blow
## made with a hand slower than EFFORT_FULL is that share of itself (not under EFFORT_MIN); a blow under its ceiling, a thrust, a bite and a thrown weapon (no hand) are as they were.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _man(m: Match) -> Fighter:
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(-6.0, 0.1, -6.0), "yaw": 0.0})
	e.erase("bot")
	e.drive = func(_e): return {}
	return e.f

## What a blow of strength `J` of a held `type` weapon with a hand of `hand` m/s (no `hand` key when it is under 0) does to the middle of a man's `part_name`: the damage the blow reports (res.dmg).
func _dmg(J: float, hand: float, part_name := "torso", type := "edge", weapon := true) -> float:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "decrees": [], "hazards": [], "headless": true, "seed": 3})
	m.me.f.teleport(Vector3(12, 0.02, 12))
	var f := _man(m)
	await _steps(5)
	var part: VoxelPart = f.by_name[part_name]
	var b := part.global_transform.basis.orthonormalized()
	var face := Vector3(0, 0, 1)
	var hit := {"impulse": J, "type": type, "hardness": 0.9, "sharpness": 0.7 if type == "edge" else 0.0, "point": part.global_transform * (face * part.half_ext * 0.9), "dir": b * -face, "axis": b * Vector3(1, 0, 0), "edge": b * -face, "heavy": clampf((J - 15.0) / 50.0, 0.0, 1.0), "wsz": 1.0, "weapon": weapon, "mass": 3.0, "blade": Vector3(0.028, 0.15, 0.15)}
	if hand >= 0.0:
		hit["hand"] = hand
	part.hp = 100000.0
	var res: Dictionary = f.apply_hit(part, hit)
	var out := float(res.get("dmg", 0.0))
	m.queue_free()
	await _steps(1)
	return out

func test_a_blow_at_its_ceiling_is_held_to_what_the_hand_gives_it() -> void:
	var full: float = await _dmg(90.0, -1.0)
	var at9: float = await _dmg(90.0, 9.0)
	var at6: float = await _dmg(90.0, 6.0)
	var at4: float = await _dmg(90.0, 4.0)
	var at1: float = await _dmg(90.0, 1.0)
	print("   a blow of J 90 on a man's torso: no hand %.1f, 9 m/s %.1f, 6 m/s %.1f, 4 m/s %.1f, 1 m/s %.1f" % [full, at9, at6, at4, at1])
	t.check(full > 5.0, "a blow of J 90 does harm (%.1f)" % full)
	t.check(absf(at9 - full) < 0.05 * full, "with a hand of EFFORT_FULL it is the most it is (%.1f, %.1f)" % [at9, full])
	t.check(absf(at6 - full * 6.0 / Fighter.EFFORT_FULL) < 0.08 * full, "at 6 m/s it is %.0f%% of it (%.1f of %.1f)" % [100.0 * 6.0 / Fighter.EFFORT_FULL, at6, full])
	t.check(absf(at4 - full * 4.0 / Fighter.EFFORT_FULL) < 0.08 * full, "at 4 m/s %.0f%% (%.1f)" % [100.0 * 4.0 / Fighter.EFFORT_FULL, at4])
	t.check(absf(at1 - full * Fighter.EFFORT_MIN) < 0.08 * full, "and never under %.0f%% of it, whatever the weight behind a hand that hardly moves (%.1f)" % [100.0 * Fighter.EFFORT_MIN, at1])

func test_a_blow_under_its_ceiling_is_as_it_was() -> void:
	var weak: float = await _dmg(5.0, -1.0)
	var weak_slow: float = await _dmg(5.0, 4.0)
	t.check(weak > 0.0 and absf(weak_slow - weak) < 0.05 * weak + 0.01, "a light blow (J 5) does what it did with a slow hand (%.2f, %.2f)" % [weak, weak_slow])

func test_what_is_not_a_held_edge_or_crushing_weapon_is_not_held() -> void:
	var thrown: float = await _dmg(90.0, 99.0)
	var full: float = await _dmg(90.0, -1.0)
	t.check(absf(thrown - full) < 0.02 * full, "a blow without a hand (a thrown weapon, a creature's: `hand` 99) is not held (%.1f, %.1f)" % [thrown, full])
	var point_slow: float = await _dmg(90.0, 3.0, "torso", "point")
	var point_full: float = await _dmg(90.0, -1.0, "torso", "point")
	t.check(absf(point_slow - point_full) < 0.02 * point_full + 0.01, "nor is a thrust (%.1f, %.1f)" % [point_slow, point_full])
	var not_weapon: float = await _dmg(90.0, 3.0, "torso", "edge", false)
	t.check(absf(not_weapon - full) < 0.02 * full, "nor a blow that is no weapon's (%.1f)" % not_weapon)

func test_a_limb_and_a_head_are_held_the_same_way() -> void:
	for pn in ["head", "thighR"]:
		var full: float = await _dmg(90.0, -1.0, pn)
		var slow: float = await _dmg(90.0, 4.5, pn)
		t.check(slow < 0.7 * full and slow > 0.3 * full, "%s: a blow with a hand of 4.5 m/s does %.0f%% of one with no hand (%.1f of %.1f)" % [pn, 100.0 * slow / maxf(0.01, full), slow, full])

func test_the_ceiling_can_be_lifted() -> void:
	Fighter.effort_ceiling_on = false
	var slow: float = await _dmg(90.0, 3.0)
	var full: float = await _dmg(90.0, -1.0)
	Fighter.effort_ceiling_on = true
	t.check(absf(slow - full) < 0.02 * full, "with it lifted a slow hand's blow is a full one (%.1f, %.1f)" % [slow, full])
