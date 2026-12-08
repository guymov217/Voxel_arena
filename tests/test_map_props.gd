extends Node
## The loose things of the arenas (MapProps; the owner: "make sure there are things that can be destroyed and that the players can pick up, use and strike with"): an amphora, a stool, a
## chariot's wheel, a pitchfork, a marble bust, a bronze censer, a chunk of marble, a plank. Each is a weapon made of voxels: it lies where the arena has it, a man takes it up, strikes and
## throws with it, and it comes apart, clay and marble in bursts. They are in every fight a player begins (opts.props), not in one set up by hand; the guests are told them by their kind,
## and a bot takes one only when he has lost the weapon he came with.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _match(arena: String, extra := {}) -> Match:
	seed(5)
	var m := Match.new()
	add_child(m)
	var o := {"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 5, "decrees": [], "hazards": [], "arena": arena, "loadout": {"main": "gladius", "off": ""}, "props": true}
	o.merge(extra, true)
	m.setup(o)
	return m

func _props(m: Match) -> Array:
	return m.combat.loose_weapons.filter(func(w): return is_instance_valid(w) and w.design.get("prop") != null)

func test_every_kind_is_a_weapon_a_man_can_hold() -> void:
	var names := {}
	for k in MapProps.kinds():
		var d := MapProps.design(k)
		t.check(not d.is_empty() and d.get("prop") == k and d.get("kind", "weapon") == "weapon", "%s: a design, and known for a thing of the arena's" % k)
		var st := ForgeLib.compute_stats(d)
		t.check(bool(st.hasGrip), "%s: it has a grip for the hand" % k)
		t.check(not bool(st.tooHeavy), "%s: it can be swung in the hands it asks for (%s)" % [k, "both" if d.twoHanded else "one"])
		var n: int = (d.voxels as Array).size()
		t.check(n >= 40 and n <= 320, "%s: of %d voxels" % [k, n])
		var w := Weapon.new()
		add_child(w)
		w.setup(d)
		t.check(w.mass >= 0.8 and w.mass <= 5.0, "%s: %.2f kg" % [k, w.mass])
		t.eq(w.shatters, ["amphora", "bust", "chunk"].has(k), "%s: of what bursts, or not" % k)
		w.queue_free()
		t.check(MapProps.design(k).voxels == d.voxels, "%s: the same thing every time it is made" % k)
		names[String(d.name)] = true
	t.eq(names.size(), MapProps.kinds().size(), "each has a name of its own")
	t.check(MapProps.design("no such thing").is_empty(), "a kind nobody knows is nothing")

func test_they_lie_where_the_arena_has_them() -> void:
	for arena in ["colosseum", "temple", "hippodrome"]:
		var m := _match(arena)
		await _steps(300)
		var ps := _props(m)
		var want := MapProps.places(arena)
		t.eq(ps.size(), want.size(), "%s: its loose things lie about (%d)" % [arena, want.size()])
		t.check(want.size() >= 5, "%s: there are some" % arena)
		var obs := ArenaMap.obstacles_of(m.arena)
		var half := ArenaMap.half_of(arena)
		var spawns: Array = ArenaMap.spawn_list(arena, "a") + ArenaMap.spawn_list(arena, "b")
		for i in mini(ps.size(), want.size()):
			var w: Weapon = ps[i]
			var p: Vector3 = w.global_position
			var k := String(w.design.prop)
			t.check(w.linear_velocity.length() < 0.2 and p.y > -0.06 and p.y < 0.7, "%s: the %s lies still on the ground (%.2f m up, %.2f m/s)" % [arena, k, p.y, w.linear_velocity.length()])
			t.check(Vector2(p.x - want[i].pos.x, p.z - want[i].pos.z).length() < 1.6, "%s: the %s near where the arena has it" % [arena, k])
			if ArenaMap.has(arena):
				var worst := 99.0
				for o in obs:
					worst = minf(worst, Vector2(maxf(maxf(o.min.x - p.x, 0.0), p.x - o.max.x), maxf(maxf(o.min.y - p.z, 0.0), p.z - o.max.y)).length())
				t.check(worst > 0.25 and half.x - absf(p.x) > 0.3 and half.y - absf(p.z) > 0.3, "%s: the %s at (%.1f, %.1f) is on open ground (%.2f m off the cover)" % [arena, k, p.x, p.z, worst])
			else:
				t.check(Vector2(p.x, p.z).length() < Arena.RADIUS - 0.8, "%s: the %s is on the sand" % [arena, k])
			if MapProps.UPRIGHT.has(k):
				t.check(w.global_transform.basis.y.y > 0.9, "%s: the %s stands (%.2f)" % [arena, k, w.global_transform.basis.y.y])
			for s in spawns:
				t.check(Vector2(p.x - s.x, p.z - s.z).length() > 1.2, "%s: the %s is not where a fighter comes in" % [arena, k])
		m.let_go()
		m.queue_free()
		await _steps(4)

## Only where the start asks for them, and never in the yard, the circus or the first lesson.
func test_only_in_a_fight_that_asks_for_them() -> void:
	var m := _match("colosseum", {"props": false})
	await _steps(10)
	t.eq(_props(m).size(), 0, "a fight set up without them has none")
	m.let_go()
	m.queue_free()
	await _steps(3)
	var bare := Match.new()
	add_child(bare)
	bare.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 5})
	await _steps(10)
	t.eq(_props(bare).size(), 0, "nor one that says nothing of them (a test, a tool)")
	bare.let_go()
	bare.queue_free()
	await _steps(3)
	for o in [{"mode": "yard"}, {"mode": "training", "tutorial": true, "training": {"enemy": "none"}}]:
		var y := Match.new()
		add_child(y)
		var opts := {"headless": true, "seed": 5, "decrees": [], "hazards": [], "props": true}
		opts.merge(o, true)
		y.setup(opts)
		await _steps(10)
		t.eq(_props(y).size(), 0, "none in %s" % ("the first lesson" if o.get("tutorial", false) else String(o.mode)))
		y.let_go()
		y.queue_free()
		await _steps(3)
	t.check(Match.NO_PROP_MODES.has("circus") and Match.NO_PROP_MODES.has("yard"), "nor in the games of the circus")

## A man takes one up, and it is his weapon: it comes apart as he strikes with it, clay and marble in bursts, wood slowly.
func test_a_man_takes_one_up_and_it_breaks_as_he_strikes() -> void:
	var m := _match("temple")
	await _steps(120)
	var f: Fighter = m.me.f
	var amphora: Weapon = _props(m).filter(func(w): return w.design.prop == "amphora")[0]
	var mine = f.weapons.R
	if mine != null:
		f.drop_weapon("R") if f.has_method("drop_weapon") else f.throw_weapon("R", null, 0.1)
	await _steps(10)
	t.check(f.pick_up("R", amphora), "he takes the amphora up")
	t.check(f.weapons.R == amphora and amphora.holder == f, "it is in his hand")
	await _steps(30)
	# Blows with it, as Combat scores them (a blow of 20 N s into flesh, then bone): it bursts.
	var n0 := amphora.alive_count()
	var far := func(w: Weapon) -> int:
		var best := -1
		var by := -INF
		for i in w.vox.size():
			if w.alive[i] and float(w.vox[i][1]) > by and str(w.vox[i][4]) != "grip":
				by = float(w.vox[i][1])
				best = i
		return best
	var blows := 0
	while amphora.alive_count() > n0 / 2 and blows < 12:
		var i: int = far.call(amphora)
		if i < 0:
			break
		amphora.knock(i, Weapon.chip_score(20.0 * 5.0, 0.2, 0.55))
		blows += 1
	t.check(blows <= 3 and amphora.alive_count() <= n0 / 2, "a clay amphora is half gone in a blow or two on bone (%d blows, %d of %d voxels left)" % [blows, amphora.alive_count(), n0])
	# Marble: a few. Wood: it lasts.
	for kase in [["bust", 2.0, 0.5, 10], ["stool", 0.0, 0.35, 99]]:
		var d := MapProps.design(String(kase[0]))
		var w := Weapon.new()
		add_child(w)
		w.setup(d)
		var w0 := w.alive_count()
		var b := 0
		while w.alive_count() > w0 / 2 and b < 40:
			var i2: int = far.call(w)
			if i2 < 0:
				break
			w.knock(i2, Weapon.chip_score(30.0 * maxf(0.25, float(kase[1])), float(kase[2]), 0.85))
			b += 1
		if int(kase[3]) < 99:
			t.check(b <= int(kase[3]), "a %s is half gone in a few hard blows on armour (%d)" % [kase[0], b])
		else:
			t.check(b >= 15, "a %s takes many (%d and more)" % [kase[0], b])
		w.queue_free()
	m.let_go()
	m.queue_free()
	await _steps(4)

## Thrown at the ground or let fall, what shatters breaks; set down, or lying where the arena put it, it does not.
func test_what_shatters_breaks_on_the_ground_it_is_thrown_at() -> void:
	var m := _match("colosseum", {"props": false})
	await _steps(30)
	var lying := m.spawn_loose_weapon(MapProps.design("amphora"), Vector3(3, MapProps.DROP_LYING, 3))
	lying.rotation = Vector3(PI * 0.5, 0, 0)
	var thrown := m.spawn_loose_weapon(MapProps.design("amphora"), Vector3(-3, 2.2, 3))
	thrown.linear_velocity = Vector3(0, -9.0, 0)
	var stool := m.spawn_loose_weapon(MapProps.design("stool"), Vector3(0, 2.2, 5))
	stool.linear_velocity = Vector3(0, -9.0, 0)
	var n_l := lying.alive_count()
	var n_t := thrown.alive_count()
	var n_s := stool.alive_count()
	await _steps(180)
	t.eq(lying.alive_count(), n_l, "an amphora put down where it lies is whole")
	t.check(not is_instance_valid(thrown) or thrown.alive_count() < n_t * 0.8, "one dashed on the ground at 9 m/s is broken (%s of %d left)" % [str(thrown.alive_count()) if is_instance_valid(thrown) else "none", n_t])
	t.eq(stool.alive_count(), n_s, "a stool thrown down the same way is whole: wood does not shatter")
	m.let_go()
	m.queue_free()
	await _steps(4)

## A bot sent in with his fists fights with them; one who has lost his weapon takes up what lies near.
func test_a_bot_takes_one_only_when_he_has_lost_his_weapon() -> void:
	var m := _match("colosseum", {"props": false})
	await _steps(20)
	m.me.f.global_position = Vector3(0, 0.1, -12)
	var prop := m.spawn_loose_weapon(MapProps.design("stool"), Vector3(2.0, MapProps.DROP_STANDING, 4.0))
	var bare = m.spawn_fighter({"kind": "bot", "name": "Bare", "loadout": {"main": "", "off": ""}, "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 4), "yaw": PI, "diff": 0.6})
	var armed = m.spawn_fighter({"kind": "bot", "name": "Armed", "loadout": {"main": "gladius", "off": ""}, "team": Match.ENEMY_TEAM, "pos": Vector3(4, 0.1, 4), "yaw": PI, "diff": 0.6})
	t.check(not bare.bot.came_armed and armed.bot.came_armed, "the wits of each know how he came")
	var world := {"loose": [prop], "allies": [], "obstacles": [], "map": "", "hazards": m.hazards}
	var foe: Fighter = m.me.f
	var inp_bare: Dictionary = bare.bot.update(1.0 / 120.0, foe, world)
	t.check(not inp_bare.get("grab", false) and not (inp_bare.get("faceAt") is Vector3 and (inp_bare.faceAt as Vector3).distance_to(prop.grip_world()) < 0.01), "one sent in with his fists does not go for the stool")
	# The armed man loses his sword: now the stool is for him.
	armed.f.throw_weapon("R", null, 0.3, Vector3(1, 0.2, 0))
	await _steps(40)
	t.check(armed.f.weapons.R == null, "he has lost his sword")
	world.loose = [prop]
	var went := false
	for i in 30:
		var inp: Dictionary = armed.bot.update(1.0 / 120.0, foe, world)
		if inp.get("faceAt") is Vector3 and (inp.faceAt as Vector3).distance_to(prop.grip_world()) < 0.05:
			went = true
			break
	t.check(went, "and goes for the stool that lies near")
	m.let_go()
	m.queue_free()
	await _steps(4)

## The guests are told a loose thing by its kind, and build the same thing.
func test_a_guest_builds_what_it_is_told() -> void:
	var g := Match.new()
	add_child(g)
	g.setup({"mode": "campaign", "coop": true, "stage": 3, "role": "guest", "headless": true, "seed": 5, "decrees": [], "hazards": [], "arena": "temple", "props": true})
	await _steps(3)
	t.eq(_props(g).size(), 0, "a guest puts none down himself: the host's are told him")
	g.guest_message("wspawn", {"w": 41, "key": "", "prop": "bust", "p": [3.0, 0.2, 4.0]})
	g.guest_message("wspawn", {"w": 42, "key": "", "prop": "the moon", "p": [3.0, 0.2, 5.0]})
	g.guest_message("wspawn", {"w": 43, "key": "", "prop": 7, "p": [3.0, 0.2, 6.0]})
	await _steps(2)
	var got = g.loose_ids.get(41)
	t.check(got != null and is_instance_valid(got) and String(got.design.name) == "Marble Bust" and got.vox.size() == (MapProps.design("bust").voxels as Array).size(), "told of a bust, it has a bust")
	t.check(not g.loose_ids.has(42) and not g.loose_ids.has(43), "told of a kind nobody knows, it has nothing")
	g.queue_free()
	await _steps(3)
