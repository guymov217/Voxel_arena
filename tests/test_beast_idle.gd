extends Node
## A many-headed beast with nobody to fight is not a statue (user, the hydra: "something about it does not look natural at all": five necks straight up like the fingers of a hand, not stirring while it was
## cut at). In training a beast told not to fight has no prey (Match: `target` null), and its necks and heads were driven to their rest and a swing of 0.08 rad: it stood. Now they weave, each on its own beats
## (Beast.WEAVE_*), and they look at the man who stands by it (Beast.watch), following him as he goes round. A beast that does fight is driven as it was (the weave is for the one without prey).

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _setup(behaviour: String) -> Array:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "hydra", "behaviour": behaviour, "respawn": false}, "headless": true, "decrees": [], "hazards": [], "seed": 5})
	m.me.drive = func(_e): return {}
	var b: Beast = null
	for e in m.entities:
		if e.kind == "beast":
			b = e.f
	return [m, b]

## Where each head is, in the hydra's own frame (the body's yaw taken out), every quarter second for `secs`.
func _track(b: Beast, secs: float) -> Dictionary:
	var out := {}
	for h in b.heads:
		out[h] = []
	var n := int(secs * 4.0)
	for k in n:
		await _steps(30)
		var inv := Basis(Vector3.UP, -b.yaw)
		for h in b.heads:
			(out[h] as Array).append(inv * (h.global_position - b.torso.global_position))
	return out

func _range(pts: Array) -> float:
	var r := 0.0
	for a in pts:
		for c in pts:
			r = maxf(r, (a as Vector3).distance_to(c))
	return r

func test_a_hydra_with_no_prey_weaves_its_heads() -> void:
	var s := await _setup("still")
	var m: Match = s[0]
	var b: Beast = s[1]
	t.check(b != null and b.species == "hydra", "a hydra stands in the sparring ring")
	t.check(b.target == null, "told not to fight, it has no prey")
	await _steps(120)
	var tr: Dictionary = await _track(b, 10.0)
	var most := 0.0
	var least := INF
	for h in tr:
		var r := _range(tr[h])
		most = maxf(most, r)
		least = minf(least, r)
	print("   hydra heads' range over 10 s: least %.2f m, most %.2f m (S %.2f)" % [least, most, b.S])
	t.check(least > 0.13 * b.S, "every head moves about (%.2f m at the least, S %.2f; as it was, 0.25 to 0.29)" % [least, b.S])
	m.queue_free()

func test_a_hydra_with_no_prey_watches_the_man_and_follows_him() -> void:
	var s := await _setup("still")
	var m: Match = s[0]
	var b: Beast = s[1]
	await _steps(120)
	var side := {}
	for x in [8.0, -8.0]:
		m.me.f.teleport(Vector3(x, 0, b.torso.global_position.z))
		await _steps(180)
		var tr: Dictionary = await _track(b, 4.0)
		var sx := 0.0
		var n := 0
		var toward: Vector3 = (m.me.f.torso.global_position - b.torso.global_position) * Vector3(1, 0, 1)
		var tw_in: Vector3 = Basis(Vector3.UP, -b.yaw) * toward.normalized()
		for h in tr:
			for p in tr[h]:
				sx += (p as Vector3).dot(tw_in)
				n += 1
		side[x] = sx / float(n)
		print("   the man at x=%+.0f: heads lean toward him by %.2f m on average" % [x, side[x]])
	t.check(float(side[8.0]) > 0.2 and float(side[-8.0]) > 0.2, "its heads lean toward him wherever he stands (%.2f and %.2f m; as it was, 0.08 and 0.02)" % [side[8.0], side[-8.0]])
	m.queue_free()
