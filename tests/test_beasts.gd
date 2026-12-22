extends Node
## Every beast stands; a lion hunts a man and bites him.

var t

func _world() -> TestWorld:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	return w

func _beast(w: TestWorld, species: String, pos: Vector3, yaw := 0.0) -> Beast:
	var b := Beast.new()
	w.add_child(b)
	b.build_beast(species, pos, yaw, {"seed": 7})
	w.combat.fighters.append(b)
	return b

func test_every_species_stands() -> void:
	var w := _world()
	var list := []
	var i := 0
	for k in Data.beasts:
		var a := float(i) / Data.beasts.size() * TAU
		list.append(_beast(w, k, Vector3(sin(a) * 9.0, 0.2, cos(a) * 9.0), a + PI))
		i += 1
	for s in 240:
		for b in list:
			b.control(1.0 / 120.0)
		await get_tree().physics_frame
	var bad := []
	for b in list:
		var y: float = b.torso.global_position.y
		var up: float = (PD.quat_of(b.torso) * Vector3.UP).y
		if not is_finite(y) or y < 0.05 or y > b.height * 3.0 + 1.0 or up < 0.5:
			bad.append("%s y=%.2f up=%.2f" % [b.species, y, up])
	t.check(bad.is_empty(), "all standing: " + ", ".join(bad))
	w.queue_free()

func test_a_lion_bites() -> void:
	var w := _world()
	var man := w.fighter(Vector3(0, 0, 0), PI, {"main": "gladius"}, {"name": "Man", "slot": 0})
	var lion := _beast(w, "lion", Vector3(0, 0.2, 4.0), PI)
	lion.target = man
	var bites := [0]
	w.combat.hit.connect(func(h): if h.attacker == lion: bites[0] += 1)
	for s in 120 * 20:
		man.control(1.0 / 120.0, {"main": {"x": 0.1, "y": 0.1}})
		lion.control(1.0 / 120.0)
		await get_tree().physics_frame
	t.check(bites[0] > 0, "the lion got its teeth in (%d)" % bites[0])
	t.check(man.total_hp() < 1000.0 or man.blood < 100.0, "the man is hurt")
	w.queue_free()

## A beast whose one head is beaten past use dies of it, as a man does of a ruined head (a wolf
## stood where it was, alive and harmless, and the bout went on round it: user); one frozen stiff
## by a sapphire only waits to thaw.
func test_a_head_past_use_kills_the_beast() -> void:
	var w := _world()
	var b := _beast(w, "wolf", Vector3(0, 0.2, 0))
	for i in 30:
		b.control(1.0 / 120.0)
		await get_tree().physics_frame
	t.check(b.alive, "the wolf stands")
	b.head.hp = 40.0
	b.head.frozen_until = VoxelPart.clock() + 5.0
	for i in 5:
		b.control(1.0 / 120.0)
		await get_tree().physics_frame
	t.check(b.alive, "its head frozen stiff, it lives to thaw (fn %.3f)" % b.head.function())
	b.head.frozen_until = 0.0
	var cause := [""]
	b.died.connect(func(_b, c): cause[0] = c)
	b.head.hp = 8.0
	b.control(1.0 / 120.0)
	await get_tree().physics_frame
	t.check(not b.alive, "its head beaten to a tenth of itself, it is dead (%s, fn %.3f)" % [cause[0], b.head.function()])
	w.queue_free()

## A single head on a long neck: with the neck broken (cut through, hanging by a thread or
## crushed), the ostrich is dead; a hydra only loses that head.
func test_a_broken_neck_kills_the_ostrich() -> void:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var b := _beast(w, "ostrich", Vector3(0, 0.2, 0))
	for i in 30:
		b.control(1.0 / 120.0)
		await get_tree().physics_frame
	t.check(b.alive, "the ostrich stands")
	var cause := [""]
	b.died.connect(func(_b, c): cause[0] = c)
	b.by_name.neck.hp = 0.0
	b.control(1.0 / 120.0)
	await get_tree().physics_frame
	t.check(not b.alive and cause[0] == "neck", "its neck broken, it is dead (%s)" % cause[0])
	w.queue_free()

## Finish each head with a real blow. The primary head can be the first or last to fall.
func test_only_the_last_head_knocks_out_a_beast() -> void:
	var w := _world()
	var x := -9.0
	for species in ["hydra", "cerberus", "chimera", "wolf"]:
		var b := _beast(w, species, Vector3(x, 0.2, 0))
		x += 6.0
		var order := b.heads.duplicate()
		order.erase(b.head)
		order.push_front(b.head)
		if species == "cerberus":
			order.reverse()
		var deaths := []
		b.died.connect(func(_b, cause): deaths.append(cause))
		for i in order.size():
			var h: VoxelPart = order[i]
			var label := "%s head %d" % [species, i + 1]
			b._strike(h, 0.5, 1.0, [], 0.0)
			t.check(b.strikes_with(h), label + " started a bite")
			h.hp = 0.01
			var res := b.apply_hit(h, {"impulse": 6.0, "type": "blunt", "hardness": 0.6,
				"point": h.global_position, "dir": Vector3.FORWARD})
			t.check(res.dmg > 0.0 and h.hp <= 0.0, label + " took a disabling blow")
			var left := order.size() - i - 1
			t.check(b.heads_left().size() == left, label + " exhausted just one head")
			t.check(not b.biting_heads().has(h), label + " can no longer bite")
			t.check(not b.strikes_with(h), label + " cannot finish the bite")
			if left > 0:
				t.check(b.alive and b.vitality() > 0.0 and deaths.is_empty(), label + " survived")
				b.control(1.0 / 120.0)
				t.check(b.alive and b.biting_heads().has(order[i + 1]), label + " can still fight")
			else:
				t.check(not b.alive and deaths == ["ko"], label + " caused one immediate KO")
	w.queue_free()

func test_only_the_attached_stump_drains_the_beast() -> void:
	var w := _world()
	var b := _beast(w, "hydra", Vector3.ZERO)
	var h: VoxelPart = b.head
	var neck: VoxelPart = h.parent_part
	b._strike(h, 0.5, 1.0, [], 0.0)
	h.bleed = 6.0
	h.artery = 4.0
	b.detach_limb(h, {"severed": []})
	t.check(h.severed and neck.stump and b.alive, "the head came off the living neck")
	t.check(not b.strikes_with(h), "a detached head cannot land a bite")
	var dt := 1.0 / 120.0
	var start := b.blood
	b.control(dt)
	var loss := b.blood_lost(2.5 * (1.0 - dt / 12.0), dt)
	t.check(absf(start - b.blood - loss) < 0.00001, "only the fresh neck wound drains blood")
	neck.stump_t = 12.0
	start = b.blood
	b.control(dt)
	t.check(b.blood == start and h.bleed > 0.0, "a severed head cannot drain a closed neck")
	neck.bleed = 2.0
	b.control(dt)
	t.check(b.blood < start, "new wounds on the neck still bleed")
	w.queue_free()
