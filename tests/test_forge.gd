extends Node
## The workshop's logic (forge.js): stats from voxels match the web game's exported stats, the
## drawing helpers, auto-sharpen and auto-grip, the guided cards, "surprise me".

var t

func test_stats_match_the_web_game() -> void:
	var bad := []
	var n := 0
	for k in Data.presets:
		var d: Dictionary = Data.preset(k)
		var want: Dictionary = d.get("stats", {})
		if want.is_empty() or d.get("chain") != null:
			continue
		n += 1
		var got := ForgeLib.compute_stats(d)
		var mats := {}
		for v in d.voxels:
			if v[4] == "edge" or v[4] == "point":
				mats[v[3]] = true
		for f in ["mass", "reach", "swingSpeed", "cut", "pierce", "inertia"]:
			# (The edge cuts as its better half does, ForgeLib.compute_stats: where the sharp blocks
			# are of more than one stuff, the web game's mean of them is the least it may be.)
			if (f == "cut" or f == "pierce") and mats.size() > 1:
				if float(got[f]) < float(want[f]) - 1e-3:
					bad.append("%s %s %.4f under %.4f" % [k, f, got[f], want[f]])
				continue
			if absf(float(got[f]) - float(want[f])) > 1e-3 + absf(float(want[f])) * 1e-3:
				bad.append("%s %s %.4f vs %.4f" % [k, f, got[f], want[f]])
	t.check(n > 10, "checked %d presets" % n)
	t.check(bad.is_empty(), "stats as the web game computes them %s" % str(bad.slice(0, 4)))

## A stone or a gem set into a steel edge is added to it, never takes from it (user): the edge's
## cut and the damage bar are the steel's still.
func test_what_is_added_to_an_edge_never_takes_from_it() -> void:
	var d := ForgeLib.empty_design("t")
	ForgeLib.box(d, 0, 0, 0, 4, 0, 0, "wood", "grip")
	ForgeLib.box(d, 0, 0, 5, 16, 0, 0, "steel", "edge")
	var before := ForgeLib.compute_stats(d)
	for y in [7, 10, 13]:
		d.voxels.append([1, y, 0, "stone", "edge"])
		d.voxels.append([-1, y, 0, "ruby", "edge"])
	var after := ForgeLib.compute_stats(d)
	t.check(float(after.cut) >= float(before.cut) - 1e-6, "stones and rubies on a steel edge: the cut is the steel's (%.3f, was %.3f)" % [after.cut, before.cut])
	t.check(float(ForgeLib.three_bars(after).damage) >= float(ForgeLib.three_bars(before).damage) - 1e-6, "and so is the damage bar")

func test_drawing_sharpening_and_grip() -> void:
	t.eq(ForgeLib.line_cells(Vector3i(0, 0, 0), Vector3i(0, 4, 0)).size(), 5, "a line of five")
	t.eq(ForgeLib.box_cells(Vector3i(0, 0, 0), Vector3i(1, 2, 0)).size(), 6, "a box of six")
	var d := ForgeLib.empty_design("t")
	ForgeLib.box(d, 0, 0, 0, 4, 0, 0, "wood", "blunt")
	ForgeLib.box(d, -1, 1, 5, 15, 0, 0, "steel", "blunt")
	ForgeLib.box(d, 0, 0, 16, 17, 0, 0, "steel", "blunt")
	t.check(ForgeLib.auto_sharpen(d) > 0, "auto-sharpen finds edges")
	t.check(d.voxels.any(func(v): return v[4] == "edge") and d.voxels.any(func(v): return v[4] == "point"), "an edge along the sides and a point at the tip")
	t.eq(ForgeLib.auto_grip(d), 5, "a five-voxel handle on the wood")
	t.check(ForgeLib.compute_stats(d).hasGrip, "now it can be held")

func test_cards_build_real_weapons() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for b in ForgeLib.BASES:
		var deal := ForgeLib.deal_modifiers(b, rng)
		t.check(deal.size() >= 3 and deal.all(func(k): return ForgeLib.mod_fits(k, b)), "%s: cards that fit it (%s)" % [b, str(deal)])
		var d := ForgeLib.build_from_cards(b, deal.slice(0, 2), rng)
		var st := ForgeLib.compute_stats(d)
		t.check(st.hasGrip and d.voxels.size() > 4, "%s with %s is a weapon you can hold (%s, %d voxels)" % [b, str(deal.slice(0, 2)), d.name, d.voxels.size()])
	var s := ForgeLib.surprise_weapon(rng)
	t.check(ForgeLib.compute_stats(s).hasGrip and s.name != "", "surprise: " + s.name)
	t.check(ForgeLib.blacksmith_says(s) != "", "and the smith has an opinion")

## Something silly rolls far more than it did (user: raise its randomness): a weapon of any of twelve shapes (the old eight and a fork, a paddle,
## a noodle and a crook), of any of eleven stuffs (the whole anvil, not the stock of six), and now and then a wild one, far longer or fatter than a
## sensible weapon of its shape.
func test_something_silly_rolls_far_more_than_it_did() -> void:
	var rng := RandomNumberGenerator.new()
	var shapes := {}
	var heads := {}
	var recipes := {}
	var jokes := {}
	var wild := 0
	var longest := 0.0
	var n := 400
	for seed in n:
		rng.seed = seed
		var p := ForgeLib.silly_simple(rng)
		shapes[p.shape] = true
		heads[p.mat] = true
		jokes[p.gag] = int(jokes.get(p.gag, 0)) + 1
		recipes[str([p.shape, p.blade, p.width, p.handle, p.mat, p.handleMat, p.spikes, p.twoHanded, p.throwable, p.sharp, p.gag])] = true
		if p.wild:
			wild += 1
	t.eq(shapes.size(), ForgeLib.SIMPLE_SHAPES.size() - 1, "every shape but the shield comes up (%s)" % str(shapes.keys()))
	for k in ["fork", "paddle", "noodle", "crook", "slab", "key", "glow", "wand", "crowbar", "pickaxe", "wrench", "chainsaw", "plunger", "duck", "banana", "bat", "racket", "anvil"]:
		t.check(shapes.has(k), "the new %s comes up" % k)
	t.eq(jokes.size(), ForgeLib.GAGS.size() + 1, "every joke comes up, and a weapon with none (%s)" % str(jokes))
	t.check(int(jokes.get("", 0)) > n * 0.35 and int(jokes.get("", 0)) < n * 0.65, "about half of them have a joke fastened to them (%d of %d)" % [n - int(jokes.get("", 0)), n])
	t.check(heads.size() >= 10, "heads of ten stuffs or more, gems and bone and bronze among them (%d: %s)" % [heads.size(), str(heads.keys())])
	t.check(heads.has("ruby") and heads.has("bone") and heads.has("bronze"), "the whole anvil, not the stock of six")
	t.check(recipes.size() >= n - 2, "no two alike (%d of %d)" % [recipes.size(), n])
	t.check(wild > n / 5 and wild < n / 2, "about one in three runs wild (%d of %d)" % [wild, n])
	for seed in 3000:
		rng.seed = seed
		var q := ForgeLib.silly_simple(rng)
		if q.shape == "spear" and q.wild:
			longest = maxf(longest, float(q.blade))
	t.check(longest > float(ForgeLib.SIMPLE_SHAPES.spear.blade[1]) * 1.3, "a wild spear is far longer than a sensible one's top (%d)" % int(longest))

## ...and whatever the dice make can be held and lifted: a grip, one piece, on the grid, no heavier than the warhammer (but for the odd one at
## its smallest), and what is too heavy for one hand takes two.
func test_every_silly_weapon_can_be_held_and_lifted() -> void:
	var rng := RandomNumberGenerator.new()
	var bad := []
	var over := 0
	var n := 300
	var mods: Array = ForgeLib.MODIFIERS.keys().filter(func(k): return not ForgeLib.SET_ASIDE.has(k) and ForgeLib.mod_fits(k, "silly"))
	for seed in n:
		rng.seed = seed
		var picks := []
		for k in rng.randi_range(0, ForgeLib.MAX_PICKS):
			picks.append(mods[rng.randi_range(0, mods.size() - 1)])
		var d := ForgeLib.build_from_cards("silly", picks, rng)
		var st := ForgeLib.compute_stats(d)
		var cells := {}
		for v in d.voxels:
			cells[Vector3i(int(v[0]), int(v[1]), int(v[2]))] = true
		var why := ""
		if not st.hasGrip:
			why = "no grip"
		elif ForgeLib.pieces(cells).size() != 1:
			why = "in pieces"
		elif d.voxels.size() > ForgeLib.MAX_VOXELS or not d.voxels.all(func(v): return ForgeLib.in_grid(int(v[0]), int(v[1]), int(v[2]))):
			why = "off the grid"
		elif d.has("_ix"):
			why = "an index left in it"
		elif st.tooHeavy:
			why = "too heavy for the one hand it is made for"
		elif st.mass > ForgeLib.SILLY_MAX_MASS * 2.0:
			why = "%.1f kg" % st.mass
		if why != "" and bad.size() < 5:
			bad.append("%d %s: %s" % [seed, str(picks), why])
		if st.mass > ForgeLib.SILLY_MAX_MASS:
			over += 1
	t.check(bad.is_empty(), "%d silly weapons, each one to hold and lift %s" % [n, bad])
	t.check(over <= n / 20, "hardly any over the warhammer's weight (%d of %d)" % [over, n])

## The four new shapes are what they are called: a fork has its prongs, a paddle its flat head, a noodle is a hollow tube, a crook a hook with a point.
func test_the_new_silly_shapes_are_what_they_are_called() -> void:
	var cells_of := func(d: Dictionary) -> Dictionary:
		var c := {}
		for v in d.voxels:
			c[Vector3i(int(v[0]), int(v[1]), int(v[2]))] = [v[3], v[4]]
		return c
	var fork := ForgeLib.simple_weapon({"shape": "fork", "blade": 24, "width": 4, "handle": 5, "mat": "iron", "handleMat": "wood", "name": "f"})
	var tips: Array = fork.voxels.filter(func(v): return v[4] == "point")
	t.eq(tips.size(), 3, "a fork of width four has three prongs")
	t.check(tips.all(func(v): return v[1] == tips[0][1]), "that end at the one height")
	for variant in [0, 1]:
		var pan := ForgeLib.simple_weapon({"shape": "paddle", "blade": 20, "width": 4, "handle": 5, "mat": "iron", "handleMat": "wood", "variant": variant, "name": "p"})
		var xs: Array = pan.voxels.filter(func(v): return v[3] == "iron").map(func(v): return int(v[0]))
		t.check(xs.max() - xs.min() == 8, "a paddle's head is nine voxels across (variant %d)" % variant)
		t.check(ForgeLib.compute_stats(pan).hasGrip and ForgeLib.pieces(cells_of.call(pan)).size() == 1, "and it is held by its shaft, one piece (variant %d)" % variant)
	var tube := ForgeLib.simple_weapon({"shape": "noodle", "blade": 20, "width": 2, "handle": 5, "mat": "wood", "handleMat": "wood", "name": "n"})
	var tc: Dictionary = cells_of.call(tube)
	var mid_y := 5 + 10
	t.check(not tc.has(Vector3i(0, mid_y, 0)) and tc.has(Vector3i(2, mid_y, 0)) and tc.has(Vector3i(-2, mid_y, 0)), "a noodle of width two is a tube, hollow in the middle")
	t.check(tc.has(Vector3i(0, 5 + 1, 0)) and ForgeLib.pieces(tc).size() == 1, "closed at its foot, so it stands on its handle")
	var crook := ForgeLib.simple_weapon({"shape": "crook", "blade": 20, "width": 4, "handle": 5, "mat": "steel", "handleMat": "wood", "name": "c"})
	var cc: Dictionary = cells_of.call(crook)
	t.check(cc.has(Vector3i(4, 5 + 20, 0)), "a crook bends over at the top, four voxels across")
	t.eq(crook.voxels.filter(func(v): return v[4] == "point").size(), 1, "and the hook ends in one point")
	t.check(ForgeLib.compute_stats(crook).hasGrip and ForgeLib.pieces(cc).size() == 1, "held by its staff, one piece")
	# Building from numbers keeps its index to itself: a design in hand is scanned as ever, and a replaced voxel stays replaced.
	var d := ForgeLib.empty_design("t")
	ForgeLib.set_voxel(d, 0, 0, 0, "wood", "grip")
	ForgeLib.set_voxel(d, 0, 0, 0, "steel", "blunt")
	t.check(d.voxels.size() == 1 and d.voxels[0][3] == "steel" and not d.has("_ix"), "a voxel put on a voxel replaces it")

## The fourteen famous things are plain things of their own kind, each what it is called (no names: a nod only, as a crowbar or a key or a pan is).
func test_the_famous_things_are_what_they_are_called() -> void:
	var cells_of := func(d: Dictionary) -> Dictionary:
		var c := {}
		for v in d.voxels:
			c[Vector3i(int(v[0]), int(v[1]), int(v[2]))] = [v[3], v[4]]
		return c
	var count := func(d: Dictionary, mat: String, type := "") -> int:
		return d.voxels.filter(func(v): return v[3] == mat and (type == "" or v[4] == type)).size()
	var base := {"handle": 5, "mat": "steel", "handleMat": "wood", "name": "t"}
	var make := func(shape: String, over: Dictionary) -> Dictionary:
		var p := base.duplicate()
		p.shape = shape
		p.merge(over, true)
		return ForgeLib.simple_weapon(p)
	var slab: Dictionary = make.call("slab", {"blade": 30, "width": 7})
	var sc: Dictionary = cells_of.call(slab)
	t.check(sc.has(Vector3i(-1, 8, 1)) and sc[Vector3i(-1, 8, 1)][0] == "ruby" and sc[Vector3i(0, 8, 1)][0] == "emerald" and sc[Vector3i(1, 8, 1)][0] == "sapphire", "a slab has three gems let into its foot")
	t.check(sc.has(Vector3i(3, 20, 0)) and sc[Vector3i(3, 20, 0)][1] == "edge" and not sc.has(Vector3i(4, 20, 0)), "seven across, edged along its one side")
	var key: Dictionary = make.call("key", {"blade": 30, "width": 4, "mat": "gold", "handleMat": "iron"})
	var kc: Dictionary = cells_of.call(key)
	t.check(not kc.has(Vector3i(0, 32, 0)) and kc.has(Vector3i(3, 32, 0)) and kc[Vector3i(3, 32, 0)][0] == "gold", "a giant key's ring is hollow, in gold")
	t.eq(key.voxels.filter(func(v): return v[4] == "edge").size(), 4, "and the teeth of its bit are four voxels")
	var glow: Dictionary = make.call("glow", {"blade": 24, "width": 1, "mat": "emerald"})
	t.check(count.call(glow, "emerald") >= 60 and count.call(glow, "emerald", "edge") == 40 and count.call(glow, "emerald", "point") == 1, "a glow stick is a gem blade, edged on both sides and pointed")
	var wand: Dictionary = make.call("wand", {"blade": 12, "width": 1, "mat": "wood"})
	t.check(wand.voxels.size() < 30 and count.call(wand, "emerald", "point") == 1, "a wand is a stick with a gem for a tip (%d voxels)" % wand.voxels.size())
	var bar: Dictionary = make.call("crowbar", {"blade": 20, "width": 3, "mat": "iron"})
	var bc: Dictionary = cells_of.call(bar)
	t.check(bc.has(Vector3i(4, 25, 0)) and bc[Vector3i(4, 21, 0)][1] == "point" and count.call(bar, "iron", "point") == 1, "a crowbar bends over at the top into a claw that ends in one point")
	var pick: Dictionary = make.call("pickaxe", {"blade": 24, "width": 5})
	var pk: Dictionary = cells_of.call(pick)
	t.check(pk[Vector3i(7, 26, 0)][1] == "point" and pk[Vector3i(-7, 26, 0)][1] == "point" and count.call(pick, "steel", "point") == 2, "a pickaxe's two ends curve down to a point each")
	var wr: Dictionary = make.call("wrench", {"blade": 24, "width": 4, "mat": "iron"})
	var wc: Dictionary = cells_of.call(wr)
	t.check(wc.has(Vector3i(-2, 26, 0)) and not wc.has(Vector3i(2, 26, 0)) and wc.has(Vector3i(2, 28, 0)) and wc.has(Vector3i(2, 24, 0)), "a wrench's jaw is closed behind and open to the side, a lip above and below")
	var saw: Dictionary = make.call("chainsaw", {"blade": 24, "width": 1})
	t.check(count.call(saw, "steel", "point") >= 16 and count.call(saw, "iron") >= 20, "a chainsaw has its motor and the teeth of its bar (%d teeth)" % count.call(saw, "steel", "point"))
	var plunger: Dictionary = make.call("plunger", {"blade": 20, "width": 3, "mat": "rubber"})
	var pc: Dictionary = cells_of.call(plunger)
	t.check(count.call(plunger, "rubber") >= 40 and not pc.has(Vector3i(0, 25, 0)) and pc.has(Vector3i(3, 25, 0)) and pc.has(Vector3i(0, 23, 0)), "a plunger's cup is of rubber, a bowl with its mouth up")
	var duck: Dictionary = make.call("duck", {"blade": 20, "width": 3, "mat": "rubber"})
	var dcells: Dictionary = cells_of.call(duck)
	t.check(count.call(duck, "rubber") >= 80 and count.call(duck, "gold") == 3 and dcells.has(Vector3i(3, 26, 0)) and dcells[Vector3i(3, 26, 0)][0] == "lead", "a rubber duck is of rubber, with a gold beak and an eye")
	var banana: Dictionary = make.call("banana", {"blade": 20, "width": 3, "mat": "rubber"})
	var bxs: Array = banana.voxels.filter(func(v): return v[3] == "rubber").map(func(v): return int(v[0]))
	t.check(bxs.max() >= 8 and count.call(banana, "rubber", "point") == 3, "a banana is a curve of rubber that ends in a point (%d across)" % (bxs.max() - bxs.min()))
	var bat: Dictionary = make.call("bat", {"blade": 24, "width": 2, "mat": "wood"})
	var batc: Dictionary = cells_of.call(bat)
	var row := func(y: int) -> int:
		return batc.keys().filter(func(c): return c.y == y).size()
	t.check(int(row.call(8)) == 1 and int(row.call(15)) == 9 and int(row.call(25)) == 21, "a bat thickens toward its top (%d, %d, %d)" % [row.call(8), row.call(15), row.call(25)])
	var racket: Dictionary = make.call("racket", {"blade": 24, "width": 3})
	var rc: Dictionary = cells_of.call(racket)
	t.check(rc[Vector3i(4, 25, 0)][0] == "steel" and rc[Vector3i(0, 25, 0)][0] == "leather" and not rc.has(Vector3i(2, 27, 0)), "a racket is a hoop with a cross of strings, light as air")
	var anvil: Dictionary = make.call("anvil", {"blade": 14, "width": 3, "mat": "iron"})
	var ac: Dictionary = cells_of.call(anvil)
	t.check(ac.has(Vector3i(-4, 17, 0)) and ac.has(Vector3i(8, 18, 0)) and ac[Vector3i(9, 18, 0)][1] == "point" and ac.has(Vector3i(1, 14, 0)) and not ac.has(Vector3i(2, 14, 0)), "an anvil: a narrow waist, a broad face and a horn drawn out to a point")
	for d in [slab, key, glow, wand, bar, pick, wr, saw, plunger, duck, banana, bat, racket, anvil]:
		t.check(ForgeLib.compute_stats(d).hasGrip and ForgeLib.pieces(cells_of.call(d)).size() == 1 and not d.has("_ix"), "%s: a grip, one piece" % str(d.get("name")))

## A joke holds on every shape the dice deal, big or small, thin or thick: it finds something to hold on, the weapon is still one piece with its grip, and the joke's own
## stuff is on it (a feather, a gem, a fish...). A feather tickles and a rubber squeaks and a fish slaps as they do on any weapon (the stuff's own, Match._materials).
func test_every_joke_holds_on_every_shape() -> void:
	var plain := {"blade": 22, "width": 3, "handle": 5, "mat": "steel", "handleMat": "wood", "pommel": 1, "spikes": false, "twoHanded": false, "throwable": false, "sharp": 0.8, "name": "x", "gagGem": "sapphire"}
	var want := {"eyes": {"bone": 4}, "wings": {"feather": 10}, "pompom": {"feather": 15}, "cherry": {"ruby": 6, "emerald": 3}, "banner": {"wood": 3, "sapphire": 10},
		"bow": {"gold": 1, "sapphire": 8}, "bell": {"bronze": 6, "leather": 1}, "fish": {"fish": 10}, "hat": {"leather": 30}}
	var bad := []
	var combos := 0
	for sh in ForgeLib.SIMPLE_SHAPES:
		if sh == "shield":
			continue
		var rg: Dictionary = ForgeLib.SIMPLE_SHAPES[sh]
		for variant in ["plain", "wild_big", "wild_small"]:
			var p := plain.duplicate()
			p.shape = sh
			if variant != "plain":
				p.wild = true
				p.blade = int(rg.blade[1] * 1.6) if variant == "wild_big" else int(rg.blade[0] * 0.7)
				p.width = int(rg.width[1]) + 3 if variant == "wild_big" else int(rg.width[0])
			for gag in ForgeLib.GAGS:
				combos += 1
				var d := ForgeLib.simple_weapon(p)
				var before := {}
				for v in d.voxels:
					before[v[3]] = int(before.get(v[3], 0)) + 1
				var added := ForgeLib.add_gag(d, gag, p)
				var cells := {}
				var after := {}
				for v in d.voxels:
					cells[Vector3i(int(v[0]), int(v[1]), int(v[2]))] = true
					after[v[3]] = int(after.get(v[3], 0)) + 1
				var why := ""
				if added <= 0:
					why = "found nothing to hold on"
				elif ForgeLib.pieces(cells).size() != 1 or not ForgeLib.compute_stats(d).hasGrip:
					why = "broke the weapon"
				elif d.has("_ix") or not d.voxels.all(func(v): return ForgeLib.in_grid(int(v[0]), int(v[1]), int(v[2]))):
					why = "left an index or went off the grid"
				else:
					for mat in want[gag]:
						if int(after.get(mat, 0)) - int(before.get(mat, 0)) < int(want[gag][mat]):
							why = "too little %s (%d)" % [mat, int(after.get(mat, 0)) - int(before.get(mat, 0))]
				if why != "" and bad.size() < 6:
					bad.append("%s/%s/%s: %s" % [sh, variant, gag, why])
	t.check(bad.is_empty(), "%d jokes on shapes, each holds %s" % [combos, bad])
	t.eq(ForgeLib.add_gag(ForgeLib.simple_weapon(plain), "nonsense"), 0, "a joke that is not one adds nothing")

## And the words and the things have no one's name on them (the owner: references to the series and the games, but no names, so that no one's rights are touched): the labels, the
## names, the joke words and the library's own text are looked through for the names of what they nod at.
func test_the_new_things_carry_no_names() -> void:
	var banned := ["lightsaber", "keyblade", "buster sword", "master sword", "mjolnir", "excalibur", "pokemon", "pikachu", "mario", "zelda", "minecraft", "star wars", "half-life", "gordon freeman",
		"thanos", "hylian", "triforce", "ganon", "final fantasy", "kingdom hearts", "negan", "lucille", "bat'leth", "narsil", "glamdring", "witcher", "geralt", "simpsons", "spongebob", "disney",
		"nintendo", "marvel", "tolkien", "gravity gun", "portal gun"]
	var text := []
	for k in ForgeLib.SIMPLE_SHAPES:
		text.append(String(ForgeLib.SIMPLE_SHAPES[k].label))
	for k in ForgeLib.NOUN:
		for w in ForgeLib.NOUN[k]:
			text.append(String(w))
	for k in ForgeLib.GAGS:
		text.append(String(ForgeLib.GAGS[k]))
	text.append(FileAccess.get_file_as_string("res://scripts/game/forge_lib.gd"))
	var hits := []
	for chunk in text:
		var low: String = String(chunk).to_lower()
		for b in banned:
			var re := RegEx.create_from_string("(^|[^a-z])" + String(b).replace("-", "\\-").replace("'", "\\'") + "([^a-z]|$)")
			if re.search(low) != null:
				hits.append(b)
	t.check(hits.is_empty(), "no name of any series or game in the library's words or its source %s" % [hits])

## Surprise me carries a joke now and then too (about one weapon in three), and is none the worse for it.
func test_surprise_me_carries_a_joke_now_and_then() -> void:
	var rng := RandomNumberGenerator.new()
	var jokes := 0
	var n := 400
	var bad := 0
	for seed in n:
		rng.seed = seed
		var d := ForgeLib.surprise_weapon(rng)
		for adj in ForgeLib.GAGS.values():
			if String(d.name).begins_with(String(adj)):
				jokes += 1
				break
		var cells := {}
		for v in d.voxels:
			cells[Vector3i(int(v[0]), int(v[1]), int(v[2]))] = true
		if not ForgeLib.compute_stats(d).hasGrip or ForgeLib.pieces(cells).size() != 1 or d.has("_ix"):
			bad += 1
	t.check(jokes > n * 0.25 and jokes < n * 0.45, "about one in three has a joke in its name (%d of %d)" % [jokes, n])
	t.eq(bad, 0, "and every one of them is a weapon to hold, in one piece")

func test_a_dragged_stroke_builds_many_voxels_with_one_undo() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.open(Data.preset("gladius"), 9999, func(_d, _c): pass)
	f.mode = "voxels"
	f.mirror = false
	f.mirror_z = false
	var keys: Array = f.cells.keys().filter(func(c): return not f.cells.has(c + Vector3i(0, 0, 1)))
	keys.sort_custom(func(a, b): return a.y < b.y)
	f.tool = "build"
	f.mat = "gold"
	var undo0: int = f.undo_stack.size()
	f.stroke = {"erase": false, "done": {}, "undo": false}
	for c in keys.slice(0, 12):
		f._apply({"hit": c, "place": c + Vector3i(0, 0, 1)})
		f._apply({"hit": c, "place": c + Vector3i(0, 0, 1)})   # the mouse lingers on a cell
	f.stroke = {}
	var gold := 0
	for c in keys.slice(0, 12):
		if f.cells.get(c + Vector3i(0, 0, 1), ["", ""])[0] == "gold":
			gold += 1
	t.check(gold >= 10, "the stroke built on the faces it passed over (%d)" % gold)
	t.eq(f.undo_stack.size() - undo0, 1, "one undo takes the whole stroke back")
	t.check(not ["paint", "box"].any(func(k): return f.TOOLS.any(func(td): return td[0] == k)), "no Paint, no Box: Build does it")
	# Built in a stroke, a cell is not built on again (no tower toward the eye).
	f.tool = "build"
	var n0: int = f.cells.size()
	var base: Vector3i = keys[0]
	f.stroke = {"erase": false, "done": {}, "undo": false}
	f._apply({"hit": base, "place": base + Vector3i(0, 0, 1)})
	f._apply({"hit": base + Vector3i(0, 0, 1), "place": base + Vector3i(0, 0, 2)})
	f.stroke = {}
	t.check(f.cells.size() - n0 <= 2, "a build stroke does not stack on itself (%d added)" % (f.cells.size() - n0))
	f.queue_free()

## The kinds of weapon are told apart, a blunt one is not honed, and the smith makes any weapon
## into any other: a hammer into a blade, for what the blade is worth over the hammer.
func test_reshaping_into_another_kind_costs_the_difference() -> void:
	var want := {"gladius": "blade", "longsword": "blade", "zweihander": "blade", "dagger": "blade", "axe": "axe", "executionerAxe": "axe", "falx": "axe",
		"spear": "spear", "javelin": "spear", "trident": "spear", "mace": "blunt", "warhammer": "blunt", "hammer": "blunt",
		"roundShield": "shield", "scutum": "shield", "bow": "bow", "crossbow": "crossbow", "flail": "chain"}
	for k in want:
		t.eq(Arms.family(Data.preset(k)), want[k], k)
	var rng := RandomNumberGenerator.new()
	for b in Arms.BASE_FAMILY:
		for mods in [[], ["longer"], ["shorter"], ["heavyHead"], ["longHandle"]]:
			if mods.all(func(m): return ForgeLib.mod_fits(m, b)):
				rng.seed = 3
				var d := ForgeLib.build_from_cards(b, mods, rng)
				t.eq(Arms.family(d), Arms.BASE_FAMILY[b], "%s %s" % [b, str(mods)])
	t.check(not Arms.can_upgrade("whetstone", Data.preset("mace")) and not Arms.can_upgrade("whetstone", Data.preset("warhammer")), "no honing a mace or a hammer")
	t.check(Arms.can_upgrade("whetstone", Data.preset("gladius")), "a sword is honed")
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.open(Data.preset("warhammer"), 5000, func(_d, _c): pass)
	t.eq(f.job, "blunt", "a hammer starts with the blunt job in hand")
	f._show_mode("cards")
	var labels := []
	for c in f.find_children("*", "Button", true, false):
		labels.append(c.text)
	t.check(labels.has(Loc.t(String(Arms.base("gladius").name))), "a sword among the smith's wares for a hammer too (%s)" % str(labels.slice(0, 6)))
	# Paint an edge on it: the smith hands it over as a blade, for the difference.
	var taken := []
	f.done = func(d, c): taken.append([d, c])
	for k in f.cells.keys():
		f.cells[k] = ["steel", "edge"] if k.y > 0 else ["wood", "grip"]
	f._take()
	t.eq(taken.size(), 1, "a hammer made into a blade is taken")
	if taken.size() == 1:
		t.check(int(taken[0][1]) == f._value_now() - f.original_value, "charged what it is worth over the hammer (%d)" % int(taken[0][1]))
	f.queue_free()

## A design saved goes into My designs and loads back onto the anvil.
func test_a_saved_design_loads_back() -> void:
	var keep = Save.get_value("forge_gallery", [])
	Save.set_value("forge_gallery", [])
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.free_build = true
	f.open(Data.preset("axe"), 0, func(_d, _c): pass)
	f.name_edit.text = "My Axe"
	f._save_design()
	var g: Array = f.gallery()
	t.eq(g.size(), 1, "one design saved")
	t.eq(str(g[0].name), "My Axe", "under its name")
	f._load_cells(Data.preset("gladius"))
	f._load_design(g[0])
	t.eq(f.cells.size(), Data.preset("axe").voxels.size(), "the saved axe is back on the anvil")
	f.queue_free()
	var r = load("res://scripts/ui/forge.gd").new()
	add_child(r)
	r.open(Data.preset("warhammer"), 0, func(_d, _c): pass)
	r._show_mode("gallery")
	var load_btn = null
	for c in r.find_children("*", "Button", true, false):
		if c.text == "Load":
			load_btn = c
	t.check(load_btn != null and not load_btn.disabled, "an axe design loads onto a hammer at the smith too (paid for the difference)")
	r.queue_free()
	Save.set_value("forge_gallery", keep)

## Nothing is set in the air: a new block must touch the weapon (a line or a box only where it
## does), and a cut through the weapon drops the piece without the grip.
func test_no_block_hangs_in_the_air() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.free_build = true
	f.mirror = false
	f.open(Data.preset("gladius"), 0, func(_d, _c): pass)
	var n0: int = f.cells.size()
	var top := Vector3i(0, -99, 0)
	for c in f.cells:
		if c.y > top.y:
			top = c
	f._place([top + Vector3i(0, 5, 0)])
	t.eq(f.cells.size(), n0, "a block in the air is refused")
	# A line from the tip out into the air goes on whole: each block holds on to the one before.
	f._place(ForgeLib.line_cells(top + Vector3i(0, 1, 0), top + Vector3i(0, 4, 0)))
	t.eq(f.cells.size(), n0 + 4, "a line grown from the tip goes on")
	# A line that starts in the air and never touches it: nothing.
	f._place(ForgeLib.line_cells(top + Vector3i(6, 0, 0), top + Vector3i(8, 0, 0)))
	t.eq(f.cells.size(), n0 + 4, "a line out in the air is refused")
	# Cut through the blade near the guard: the blade above falls away, the grip stays.
	var lo_y := 99
	var hi_y := -99
	for c in f.cells:
		lo_y = mini(lo_y, c.y)
		hi_y = maxi(hi_y, c.y)
	var cut_y := (lo_y + hi_y) / 2
	var row := []
	for c in f.cells:
		if c.y == cut_y:
			row.append(c)
	f._remove(row)
	t.check(f.cells.keys().all(func(c): return c.y < cut_y), "what was above the cut fell off")
	t.check(f.cells.values().any(func(v): return v[1] == "grip"), "the grip stays on the anvil")
	t.eq(ForgeLib.pieces(f.cells).size(), 1, "one piece")
	f.queue_free()

## The four tricks are set aside for now (user): not a block on the anvil, not a twist dealt, not in
## the random stock; the weapons already made with them keep them, and they are still materials.
func test_the_trick_blocks_are_set_aside_for_now() -> void:
	var forge = load("res://scripts/ui/forge.gd")
	t.eq(ForgeLib.SET_ASIDE.size(), 4, "four tricks set aside")
	var bad := []
	for m in ForgeLib.SET_ASIDE:
		if forge.MATS.has(m):
			bad.append("%s on the anvil" % m)
		if forge.MAT_GROUPS.any(func(g): return (g[1] as Array).has(m)):
			bad.append("%s in a row of swatches" % m)
		if ForgeLib.SIMPLE_MATERIALS.has(m) or ForgeLib.WILD.has(m):
			bad.append("%s in the random stock" % m)
		if not Data.materials.has(m):
			bad.append("%s no longer a material" % m)
	var rng := RandomNumberGenerator.new()
	for seed in 40:
		rng.seed = seed
		for base in ForgeLib.BASES.keys():
			for k in ForgeLib.deal_modifiers(base, rng):
				if ForgeLib.SET_ASIDE.has(k):
					bad.append("%s dealt on %s" % [k, base])
	t.check(bad.is_empty(), "the tricks are out of the forge %s" % [bad.slice(0, 6)])
	t.check(forge.MAT_GROUPS.size() == 3, "three rows of swatches: metals, wood bone stone, gems")
	# A weapon made with one still holds it: the smith's Magnetic Personality.
	var magnet := Data.preset("magnet")
	t.check(magnet.voxels.any(func(v): return String(v[3]) == "magnet"), "a weapon made with a trick keeps it")

## A blank anvil: one block of grip, and a weapon built up from it block by block; at the smith
## every block put on is paid for. The stock is the short list, each stuff for its own job.
func test_a_weapon_from_a_blank_anvil() -> void:
	t.check(not ForgeLib.SIMPLE_MATERIALS.has("fish") and not load("res://scripts/ui/forge.gd").MATS.has("fish"), "the stock is the short list")
	t.check(load("res://scripts/ui/forge.gd").MATS.has("bronze") and load("res://scripts/ui/forge.gd").MATS.has("bone"), "bronze and bone on the anvil (user)")
	t.check(load("res://scripts/ui/forge.gd").MATS.has("ruby") and load("res://scripts/ui/forge.gd").MATS.has("lead"), "gems and lead kept")
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.open(Data.preset("gladius"), 1000, func(_d, _c): pass)
	f._blank()
	t.eq(f.cells.size(), 1, "one block on the anvil")
	t.eq(String(f.cells.values()[0][1]), "grip", "and it is the grip")
	f.mirror = false
	f.mat = "wood"
	f.job = "grip"
	f._place(ForgeLib.line_cells(Vector3i(0, 1, 0), Vector3i(0, 4, 0)))
	f.mat = "steel"
	f.job = "edge"
	f._place(ForgeLib.line_cells(Vector3i(0, 5, 0), Vector3i(0, 20, 0)))
	f._place([Vector3i(-1, 10, 0), Vector3i(1, 10, 0)])
	t.check(f.cells.size() >= 21, "built up from it (%d blocks)" % f.cells.size())
	t.check(f._value_now() > 0, "and at the smith it costs (%d)" % f._value_now())
	var got := []
	f.done = func(d, c): got.append([d, c])
	f._take()
	t.check(not got.is_empty() and Arms.family(got[0][0]) == "blade", "a blade made from nothing is still a blade (%s)" % [Arms.family(got[0][0]) if not got.is_empty() else "refused"])
	f.queue_free()

## Mirror works across both planes (left-right, front-back); a held right button takes blocks
## off one at a time, not the whole weapon in a sweep; the blank anvil is for building from
## nothing, not for reshaping a weapon at the smith.
func test_mirror_both_ways_slow_erase_and_blank_only_from_scratch() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.free_build = true
	f.open(Data.preset("gladius"), 0, func(_d, _c): pass)
	f.mirror = true
	f.mirror_z = true
	t.eq(f._mirrored([Vector3i(2, 5, 1)]).size(), 4, "both planes: four alike")
	f.mirror_z = false
	t.eq(f._mirrored([Vector3i(2, 5, 1)]).size(), 2, "left-right only: two")
	f.stroke = {"erase": true, "done": {}, "undo": false}
	var first: bool = f._erase_ready()
	var second: bool = f._erase_ready()
	t.check(first and not second, "a held button waits between blocks")
	f.stroke = {}
	f.queue_free()
	var has_blank := func(fg) -> bool:
		return fg.find_children("*", "Button", true, false).any(func(b): return b.text.begins_with("Blank anvil"))
	var r = load("res://scripts/ui/forge.gd").new()
	add_child(r)
	r.open(Data.preset("gladius"), 500, func(_d, _c): pass)
	r._show_mode("cards")
	t.check(not has_blank.call(r), "reshaping at the smith: no blank anvil")
	r.queue_free()
	var sc = load("res://scripts/ui/forge.gd").new()
	add_child(sc)
	sc.scratch = true
	sc.open({"name": "New weapon", "voxels": [[0, 0, 0, "wood", "grip"]]}, 500, func(_d, _c): pass)
	sc._show_mode("cards")
	t.check(has_blank.call(sc), "from nothing: any kind, blank anvil there")
	sc.queue_free()

## Move hand: the builder drags the hand onto any block (both hands on a two-handed weapon,
## each from its own ring), and the fighter holds it there.
func test_the_builder_picks_where_the_hand_holds() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.open(Data.preset("gladius"), 1000, func(_d, _c): pass)
	var grip: Array = f.cells.keys().filter(func(k): return f.cells[k][1] == "grip")
	grip.sort_custom(func(a, b): return a.y < b.y)
	var low: Vector3i = grip[0]
	f._set_hand(low)
	var g = ForgeLib.grip_points(f._design_now())
	t.check(g != null and g.main.distance_to(Vector3(low)) < 0.01, "the hand where it was put (%s)" % [g.main if g else null])
	var w := Weapon.new()
	w.setup(f._design_now())
	t.check(w.grip_main.distance_to(Vector3(low) * Data.weapon_voxel) < 1e-4, "and the fighter holds it there")
	w.free()
	var blade = f.cells.keys().filter(func(k): return f.cells[k][1] != "grip")[0]
	f._set_hand(blade)
	t.check(ForgeLib.grip_points(f._design_now()).main.distance_to(Vector3(blade)) < 0.01, "any block will do: the hand goes onto the blade")
	f._set_hand(Vector3i(40, 40, 0))
	t.check(ForgeLib.grip_points(f._design_now()).main.distance_to(Vector3(blade)) < 0.01, "but not into thin air")
	# Dragged: pressed on the ring, the hand follows the mouse from block to block.
	f.tool = "hand"
	f.stroke = {"erase": false, "done": {}, "undo": false}
	for c in grip:
		f._apply({"hit": c, "place": c})
	f.stroke = {}
	t.check(ForgeLib.grip_points(f._design_now()).main.distance_to(Vector3(grip[grip.size() - 1])) < 0.01, "dragged along the grip, it ends where the mouse let go")
	f.design.twoHanded = true
	var high: Vector3i = grip[grip.size() - 1]
	f._set_hand(high, "main")
	f._set_hand(low, "off")
	g = ForgeLib.grip_points(f._design_now())
	t.check(g.main.distance_to(Vector3(high)) < 0.01 and g.off.distance_to(Vector3(low)) < 0.01, "two-handed: each hand where it was put")
	t.eq(f._nearest_hand(low + Vector3i(0, 1, 0)), "off", "pressed nearer the bronze ring, the other hand is taken up")
	f.queue_free()

## The hands said plainly: "Held in" One hand / Two hands, and a button for each hand puts it
## on the next block clicked (no hunting for the ring), its ring marked MAIN or OTHER.
func test_each_hand_has_its_own_button() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.open(Data.preset("longsword"), 1000, func(_d, _c): pass)
	f._show_mode("voxels")
	await get_tree().process_frame
	var texts := func() -> Array:
		var out := []
		var stack: Array = [f]
		while stack.size():
			var n: Node = stack.pop_back()
			if n is Button:
				out.append((n as Button).text)
			stack.append_array(n.get_children())
		return out
	var tx: Array = texts.call()
	t.check(tx.has("One hand") and tx.has("Two hands"), "held in one hand or two, said plainly")
	t.check(not tx.has("Main hand") and not tx.has("Other hand"), "the hands' buttons wait for the hand tool (user: far too many buttons)")
	f.tool = "hand"
	f._toolbar_ui()
	await get_tree().process_frame
	tx = texts.call()
	t.check(tx.has("Main hand") and tx.has("Other hand"), "a button for each hand of a two-handed weapon, with the hand tool in hand")
	var grip: Array = f.cells.keys().filter(func(k): return f.cells[k][1] == "grip")
	grip.sort_custom(func(a, b): return a.y < b.y)
	f.tool = "hand"
	f.hand_pick = "off"
	f.stroke = {"erase": false, "done": {}, "undo": false}
	f._apply({"hit": grip[0], "place": grip[0]})
	f.stroke = {}
	var g = ForgeLib.grip_points(f._design_now())
	t.check(g.off.distance_to(Vector3(grip[0])) < 0.01, "the other hand's button and a click: that hand goes there, wherever its ring was")
	f.hand_pick = "off"
	f.stroke = {"erase": false, "done": {}, "undo": false}
	f._apply({"hit": Vector3i(g.main), "place": Vector3i(g.main)})
	f.stroke = {}
	t.check(ForgeLib.grip_points(f._design_now()).off.distance_to(Vector3(grip[0])) < 0.01, "but not right against the main hand: two fists need room")
	var tags := []
	for c in f.weapon_root.get_children():
		if c is Label3D:
			tags.append((c as Label3D).text)
	t.check(tags.has("MAIN") and tags.has("OTHER"), "the rings are marked (%s)" % [tags])
	f.queue_free()

## Whatever the forge makes by itself (Something silly, any base card with any modifier cards,
## Surprise me) comes out in one piece: no voxel hangs in the air apart from the weapon.
func test_nothing_the_forge_makes_hangs_in_the_air() -> void:
	var cells_of := func(d: Dictionary) -> Dictionary:
		var c := {}
		for v in d.voxels:
			c[Vector3i(int(v[0]), int(v[1]), int(v[2]))] = [v[3], v[4]]
		return c
	var bad := []
	var made := 0
	var mods: Array = ForgeLib.MODIFIERS.keys()
	for seed in 400:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var base: String = "silly" if seed % 2 == 0 else ForgeLib.BASES.keys()[seed % ForgeLib.BASES.size()]
		var picks := []
		for k in rng.randi_range(0, ForgeLib.MAX_PICKS):
			picks.append(mods[rng.randi_range(0, mods.size() - 1)])
		for d in [ForgeLib.build_from_cards(base, picks, rng), ForgeLib.surprise_weapon(rng)]:
			made += 1
			var n: int = ForgeLib.pieces(cells_of.call(d)).size()
			if n != 1 and bad.size() < 5:
				bad.append("%s %s: %d pieces" % [base, picks, n])
	t.check(bad.is_empty(), "%d weapons, every one in one piece %s" % [made, bad])

## The ready-made weapons too: every one is in one piece (loose bits are joined on, not lost).
func test_every_ready_made_weapon_is_one_piece() -> void:
	var bad := []
	for k in Data.presets:
		var d: Dictionary = Data.preset(k)
		if d.has("chain"):
			continue
		var c := {}
		for v in d.get("voxels", []):
			c[Vector3i(int(v[0]), int(v[1]), int(v[2]))] = [v[3], v[4]]
		if ForgeLib.pieces(c).size() > 1:
			bad.append(k)
	t.check(bad.is_empty(), "no ready-made weapon has a piece in the air %s" % [bad])
	var loose := {"voxels": [[0, 0, 0, "wood", "grip"], [0, 1, 0, "wood", "blunt"], [3, 1, 0, "gold", "blunt"]]}
	t.eq(ForgeLib.bridge(loose), 2, "a loose voxel three cells off is joined by two")
	t.eq(loose.voxels.size(), 5, "and nothing is taken away")

## The line goes any way, from block to block, every cell joined face to face (no corner
## hanging), and its path shows while the end is picked.
func test_a_line_any_way_with_its_path_shown() -> void:
	var path := ForgeLib.line_path(Vector3i(0, 0, 0), Vector3i(4, 6, 0))
	t.eq(path[0], Vector3i(0, 0, 0), "from the start")
	t.eq(path[path.size() - 1], Vector3i(4, 6, 0), "to the end")
	var joined := true
	for i in range(1, path.size()):
		var d: Vector3i = path[i] - path[i - 1]
		if absi(d.x) + absi(d.y) + absi(d.z) != 1:
			joined = false
	t.check(joined, "slanting, still face to face all the way (%d cells)" % path.size())
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.open(Data.preset("gladius"), 9999, func(_d, _c): pass)
	f._show_mode("voxels")
	f.mirror = false
	f.tool = "line"
	var top: Vector3i = f.cells.keys().reduce(func(a, b): return a if a.y > b.y else b)
	var n0: int = f.cells.size()
	f._apply({"hit": top, "place": top + Vector3i(0, 1, 0)})
	t.check(f.line_from != null and f.line_ghost.multimesh.instance_count >= 1, "the start is shown")
	f._show_line(f._mirrored(ForgeLib.line_path(f.line_from, top + Vector3i(5, 5, 0))))
	t.check(f.line_ghost.multimesh.instance_count >= 10, "and the path to where the mouse is")
	f._apply({"hit": null, "place": top + Vector3i(5, 5, 0)})
	t.check(f.cells.size() - n0 >= 10 and f.line_ghost.multimesh.instance_count == 0, "the slanting line is built (%d blocks)" % (f.cells.size() - n0))
	f.queue_free()

## At the smith, from nothing: a saved design can be bought straight from My designs.
func test_buy_a_saved_design_at_the_smith() -> void:
	var keep = Save.get_value("forge_gallery", [])
	var d: Dictionary = Data.preset("axe").duplicate(true)
	d.name = "My axe"
	Save.set_value("forge_gallery", [d])
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.scratch = true
	var got := []
	f.open({"name": "New", "kind": "weapon", "voxels": [[0, 0, 0, "wood", "grip"]]}, 9999, func(dd, _c): got.append(dd))
	f._show_mode("gallery")
	var buy = _find_button(f, "Buy · %d" % Arms.design_price(d))
	t.check(buy != null, "a Buy button with its price on the saved design")
	if buy:
		buy.pressed.emit()
	t.check(not got.is_empty() and str(got[0].get("name", "")) == "My axe", "bought as it was designed")
	f.queue_free()
	Save.set_value("forge_gallery", keep)

func _find_button(n: Node, text: String) -> Button:
	if n is Button and (n as Button).text == text:
		return n
	for c in n.get_children():
		var b := _find_button(c, text)
		if b:
			return b
	return null

## The forge puts no weight on what is made in it (user: do not limit weapon building by weight, let
## the player find out for himself what is too heavy): a block of lead on a stick comes out of it as it
## stands, and the heaviest the room holds, a whole anvil of lead, too. Length is the one thing it
## holds a man to: the room (about 3.5 m), so no pole is built longer. A weapon pushed through the sand
## comes back up on it rather than being lost.
func test_the_forge_puts_no_weight_on_a_weapon() -> void:
	var heavy := {"name": "Anvil on a stick", "voxels": [[0, 0, 0, "wood", "grip"], [0, 1, 0, "wood", "grip"]]}
	ForgeLib.box(heavy, -3, 3, 2, 8, -2, 2, "lead", "blunt")
	var whole := {"name": "All lead", "voxels": [[0, 0, 0, "wood", "grip"], [0, 1, 0, "wood", "grip"]]}
	ForgeLib.box(whole, ForgeLib.GRID.minX, ForgeLib.GRID.maxX, 2, ForgeLib.GRID.maxY, ForgeLib.GRID.minZ, ForgeLib.GRID.maxZ, "lead", "blunt")
	t.eq((whole.voxels as Array).size(), ForgeLib.MAX_VOXELS, "the room is filled with lead, as many blocks as it holds")
	for d in [heavy, whole]:
		var kg: float = ForgeLib.compute_stats(d).mass
		t.check(kg > 40.0, "%s weighs %.0f kg, far past what a man swings" % [d.name, kg])
		var f = load("res://scripts/ui/forge.gd").new()
		add_child(f)
		var got := []
		f.free_build = true
		f.open(d, 99999, func(dd, _c): got.append(dd))
		f._take()
		t.check(got.size() == 1 and not f.cost_label.text.to_lower().contains("heavy"), "the forge lets %s out: %s" % [d.name, f.cost_label.text])
		f.queue_free()
	var pole := {"name": "Pole", "voxels": []}
	var built := 0
	for y in 800:   # (a 32 m pole)
		if ForgeLib.set_voxel(pole, 0, y, 0, "wood", "blunt"):
			built += 1
	t.check(float(built) * Data.weapon_voxel < 4.0 and built >= 80, "no pole is built past the room: %d blocks, %.1f m" % [built, float(built) * Data.weapon_voxel])
	var w := Weapon.new()
	w.setup(Data.preset("gladius"))
	add_child(w)
	w.global_position = Vector3(0, -5, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(w.global_position.y > 0.0, "a weapon through the sand is back on top (y %.2f)" % w.global_position.y)
	w.queue_free()

## Whatever its size, the whole weapon is in the forge's view: framed when it is put on the
## anvil, and the camera backs off as it is built bigger.
func test_the_whole_weapon_is_always_in_view() -> void:
	var pole := {"name": "Long pole", "voxels": []}
	for y in 86:
		pole.voxels.append([0, y, 0, "wood", "grip" if y < 8 else "blunt"])
	for d in [Data.preset("dagger"), Data.preset("zweihander"), pole]:
		var f = load("res://scripts/ui/forge.gd").new()
		add_child(f)
		f.free_build = true
		f.open(d.duplicate(true), 99999, func(_d, _c): pass)
		await get_tree().process_frame
		await get_tree().process_frame
		t.check(_all_in_view(f), "%s: all of it in view (camera %.2f m off)" % [d.name, f.dist])
		if d == pole:
			f.queue_free()
			continue
		# Built out to three metres long: the camera stays where the builder put it (it no longer
		# backs off at every block), and F frames the whole of it again.
		var dist0: float = f.dist
		var add := []
		for y in range(-14, 80):
			add.append(Vector3i(0, y, 0))
		for c in add:
			if not f.cells.has(c):
				f.cells[c] = ["wood", "blunt"]
		f._rebuild()
		await get_tree().process_frame
		t.check(is_equal_approx(f.dist, dist0), "%s built out long: the camera stayed put (%.2f m, was %.2f)" % [d.name, f.dist, dist0])
		f._frame()
		# (Two frames: the camera's frustum is brought up to date a frame late when another
		# view was taken down in the one before.)
		await get_tree().process_frame
		await get_tree().process_frame
		t.check(_all_in_view(f), "%s built out long: F brings all of it into view (camera %.2f m off)" % [d.name, f.dist])
		f.queue_free()

## The forge's anvil stands in a smithy (user: there was only a huge tiled floor without end; the
## background should fit the game and a smithy, the floor too): a room with a floor of its own,
## four walls and a roof, the hearth and the rest stood in it, all riding on the floor under the
## weapon. The weapon is lit as it always was: the room's fires light the room alone, the light
## on the anvil lights of the room only its floor, and the room throws no shadow. A wall, or the
## roof, is put away while the camera is out beyond it, and a thing on the floor while the camera
## is in it or it stands before what the camera looks at. Nothing of it can be clicked.
func test_the_anvil_stands_in_a_smithy() -> void:
	var F = load("res://scripts/ui/forge.gd")
	var missing := []
	for m in ["forge_room", "forge_hearth", "forge_bellows", "forge_coal", "forge_trough", "forge_bench", "forge_grindstone", "forge_stump", "forge_barrel", "forge_sacks"]:
		var n := VoxelArt.make(m)
		if n == null:
			missing.append(m)
		else:
			n.free()
	t.check(missing.is_empty(), "every model of the smithy is there %s" % str(missing))
	if not missing.is_empty():
		return
	var f = F.new()
	add_child(f)
	f.free_build = true
	f.open(Data.preset("gladius").duplicate(true), 99999, func(_d, _c): pass)
	await get_tree().process_frame
	# The room: a floor that ends at its walls, the walls and the roof each on their own.
	t.eq(f.room_sides.size(), F.ROOM_SIDES.size(), "its four walls and its roof")
	var floors: Array = f.floor_.find_children("floor", "MeshInstance3D", true, false)
	t.eq(floors.size(), 1, "one floor")
	if floors.size() == 1:
		var fb: AABB = (floors[0] as MeshInstance3D).get_aabb()
		t.check(fb.size.x < F.ROOM.x * 2.0 + 1.2 and fb.size.z < F.ROOM.z * 2.0 + 1.2 and fb.size.x > F.ROOM.x * 2.0 and fb.size.z > F.ROOM.z * 2.0, "the floor is the room's own, wall to wall (%.1f by %.1f m)" % [fb.size.x, fb.size.z])
		t.check(absf(fb.end.y) < 0.06, "its top where the anvil stands (%.2f)" % fb.end.y)
	var bare := []
	for k in F.ROOM_SIDES:
		var side: Node3D = f.room_sides[k]
		if side.get_parent() != f.floor_ or side.find_children("*", "MeshInstance3D", true, false).is_empty():
			bare.append(k)
	t.check(bare.is_empty(), "each of them built, and riding on the floor %s" % str(bare))
	t.check(f.decor.size() >= 20, "the hearth and the rest stand in it (%d things)" % f.decor.size())
	t.check(f.floor_.find_children("*", "CollisionObject3D", true, false).is_empty(), "nothing in it for the mouse to touch")
	# The light: the weapon in the light it always stood in.
	var lit_wrong := []
	for c in f.floor_.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var is_floor := String(mi.name) == "floor"
		if (mi.layers & F.ROOM_LAYER) == 0 or ((mi.layers & 1) != 0) != is_floor:
			lit_wrong.append(String(mi.name))
	t.check(lit_wrong.is_empty(), "the room on its own layer, only its floor in the anvil's light as well %s" % str(lit_wrong.slice(0, 4)))
	for k in F.ROOM_SIDES:
		for c in (f.room_sides[k] as Node3D).get_children():
			if c is MeshInstance3D:
				t.eq((c as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "the %s side throws no shadow" % k)
	t.check((f.vox_mi.layers & F.ROOM_LAYER) == 0, "the weapon is not on the room's layer")
	var suns: Array = f.viewport.find_children("*", "DirectionalLight3D", true, false)
	t.check(suns.size() == 1 and ((suns[0] as Light3D).light_cull_mask & F.ROOM_LAYER) == 0, "the light on the anvil leaves the room's walls alone")
	t.check(f.fire_lights.size() >= 3, "the hearth and the braziers give light (%d fires)" % f.fire_lights.size())
	for fl in f.fire_lights:
		t.eq((fl[0] as Light3D).light_cull_mask, F.ROOM_LAYER, "a fire lights the room alone")
	# A wall put away while the camera is out beyond it.
	t.check(F.room_side_hidden("n", Vector3(0, 1, -F.ROOM.z - 1.0)) and not F.room_side_hidden("n", Vector3(0, 1, 0)), "the north wall: away from beyond it, there from inside")
	t.check(F.room_side_hidden("roof", Vector3(0, F.ROOM.y + 1.0, 0)) and not F.room_side_hidden("roof", Vector3(0, 1.5, 0)), "the roof: away from above it")
	f.moved = true
	f.orbit = Vector2(0.0, 0.2)
	f.dist = 9.0
	f._place_camera()
	var seen := func() -> String:
		var out := ""
		for k in F.ROOM_SIDES:
			out += k + " " if (f.room_sides[k] as Node3D).visible else ""
		return out.strip_edges()
	t.eq(seen.call(), "n e w roof", "backed out to the south: the south wall is put away, the rest stand")
	f.orbit = Vector2(PI * 0.5, 0.3)
	f._place_camera()
	t.eq(seen.call(), "n s w", "backed up and out to the east: the roof and the east wall put away")
	f.orbit = Vector2(0.6, 1.3)
	f._place_camera()
	t.eq(seen.call(), "n s e w", "straight up over the anvil: only the roof")
	f.orbit = Vector2(0.6, 0.35)
	f.dist = 1.5
	f._place_camera()
	t.eq(seen.call(), "n s e w roof", "up close again: all of it stands")
	# A thing on the floor put away while the camera is in it, or it hides the anvil.
	var hearth: Node3D = null
	for c in f.decor:
		if ((c as Node3D).get_meta("decor_box") as AABB).has_point(Vector3(-2.4, 1.0, -F.ROOM.z + 0.6)):
			hearth = c
	t.check(hearth != null and hearth.visible, "the hearth stands against the north wall, in view")
	if hearth:
		var home: Vector3 = f.floor_.global_position
		f.cam.global_position = home + Vector3(-2.4, 1.0, -F.ROOM.z + 0.6)
		f._decor_update()
		t.check(not hearth.visible, "the camera in the hearth: it is put away")
		f.focus = home + Vector3(0, 0.5, 0)
		f.cam.global_position = home + Vector3(-2.4, 1.2, -F.ROOM.z - 2.0)
		f._decor_update()
		t.check(not hearth.visible, "the hearth between the camera and the anvil: put away")
		f.cam.global_position = home + Vector3(2.5, 1.2, 2.5)
		f._decor_update()
		t.check(hearth.visible, "and back where it does not hide the anvil")
	f.queue_free()

func _all_in_view(f) -> bool:
	var vs: float = Data.weapon_voxel
	for k in f.cells:
		var p: Vector3 = f.weapon_root.global_transform * (Vector3(k) * vs)
		if not f.cam.is_position_in_frustum(p):
			return false
	return true

func test_the_walking_keys_move_the_forge_camera() -> void:
	# The keys as bound in Controls (a fight sets them up; here, by hand).
	var pi_ = PlayerInput.new()
	add_child(pi_)
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.free_build = true
	f.open(Data.preset("gladius").duplicate(true), 99999, func(_d, _c): pass)
	await get_tree().process_frame
	var c0: Vector3 = f.cam.global_position
	var ahead: Vector3 = -f.cam.global_transform.basis.z
	Input.action_press("va_forward")
	for i in 20:
		await get_tree().process_frame
	Input.action_release("va_forward")
	t.check((f.cam.global_position - c0).dot(ahead) > 0.05, "W flies the camera on the way it looks (%.2f m)" % (f.cam.global_position - c0).dot(ahead))
	# Toward what the mouse points at, wherever that is in the view.
	var vs: Vector2 = f.viewport.size
	f.view_mouse = Vector2(vs.x * 0.85, vs.y * 0.5)
	var aim: Vector3 = f.cam.project_ray_normal(f.view_mouse)
	c0 = f.cam.global_position
	Input.action_press("va_forward")
	for i in 10:
		await get_tree().process_frame
	Input.action_release("va_forward")
	var went: Vector3 = (f.cam.global_position - c0).normalized()
	t.check(went.dot(aim) > 0.97, "toward the mouse (off by %.0f°)" % rad_to_deg(acos(clampf(went.dot(aim), -1.0, 1.0))))
	f.view_mouse = Vector2(-1, -1)
	# Right up close it still flies on (it stuck a hand's breadth short of the weapon's middle).
	f.dist = 0.15
	f._place_camera()
	c0 = f.cam.global_position
	Input.action_press("va_forward")
	for i in 10:
		await get_tree().process_frame
	Input.action_release("va_forward")
	t.check(f.cam.global_position.distance_to(c0) > 0.02, "and on, right up close")
	# A number box clicked keeps the keyboard, but not from the camera.
	var sb := SpinBox.new()
	f.add_child(sb)
	sb.get_line_edit().grab_focus()
	c0 = f.cam.global_position
	Input.action_press("va_forward")
	for i in 10:
		await get_tree().process_frame
	Input.action_release("va_forward")
	t.check(f.cam.global_position.distance_to(c0) > 0.02, "with a number box last clicked")
	sb.queue_free()
	var f0: Vector3 = f.focus
	var right: Vector3 = f.cam.global_transform.basis.x
	Input.action_press("va_right")
	for i in 20:
		await get_tree().process_frame
	Input.action_release("va_right")
	t.check((f.focus - f0).dot(right) > 0.02, "D slides it to the right")
	var y0: float = f.cam.global_position.y
	Input.action_press("va_jump")
	for i in 20:
		await get_tree().process_frame
	Input.action_release("va_jump")
	t.check(f.cam.global_position.y > y0 + 0.02, "Space lifts it")
	# Typing a name moves nothing.
	f.name_edit.grab_focus()
	var c1: Vector3 = f.cam.global_position
	Input.action_press("va_forward")
	for i in 10:
		await get_tree().process_frame
	Input.action_release("va_forward")
	t.check(f.cam.global_position.is_equal_approx(c1), "not while the name is being typed")
	f.queue_free()
	pi_.queue_free()

## The armour bench flies on the same keys.
func test_the_walking_keys_fly_the_armour_bench_camera() -> void:
	var pi_ = PlayerInput.new()
	add_child(pi_)
	var a = load("res://scripts/ui/armour_forge.gd").new()
	add_child(a)
	a.open(Armory.design_piece("torso", "iron", 0.0, 1.0, false, false, ""), "torso", func(_d): pass)
	await get_tree().process_frame
	await get_tree().process_frame
	var c0: Vector3 = a.cam.global_position
	var ahead: Vector3 = -a.cam.global_transform.basis.z
	Input.action_press("va_forward")
	for i in 20:
		await get_tree().process_frame
	Input.action_release("va_forward")
	t.check((a.cam.global_position - c0).dot(ahead) > 0.05, "W flies the bench's camera on (%.2f m)" % (a.cam.global_position - c0).dot(ahead))
	a.queue_free()
	pi_.queue_free()

## The bench's camera is worked as the forge's (user: not as easy as at the weapon forge, the
## camera moves too fast): the wheel draws it in toward the plate under the mouse, not his middle;
## the keys fly it across what is in view no faster than the forge's; Turn goes round smoothly.
func test_the_armour_bench_camera_is_worked_like_the_forge() -> void:
	var pi_ = PlayerInput.new()
	add_child(pi_)
	var a = load("res://scripts/ui/armour_forge.gd").new()
	add_child(a)
	a.open(Armory.design_piece("forearms", "iron", 0.0, 1.0, false, false, ""), "forearms", func(_d): pass)
	# With stretch enabled the container owns the viewport size, even headless.
	(a.vp.get_parent() as SubViewportContainer).custom_minimum_size = Vector2(800, 600)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	# A cell of the body away from the middle of the view, under the mouse.
	var vs: Vector2 = Vector2(a.vp.size)
	var at := Vector2(-1, -1)
	var cell := Vector3.ZERO
	for cs in a.find_children("*", "CollisionShape3D", true, false):
		if not cs.has_meta("cell"):
			continue
		var p: Vector2 = a.cam.unproject_position((cs as Node3D).global_position)
		if p.distance_to(vs * 0.5) < vs.y * 0.15 or p.x < 0.0 or p.y < 0.0 or p.x > vs.x or p.y > vs.y:
			continue
		var hit: Dictionary = a._aim(p)
		if not hit.is_empty():
			at = p
			cell = a._pos(Vector3(hit.hit))
			break
	t.check(at.x >= 0.0, "a plate's place under the mouse off the middle")
	var d0: float = a.dist
	var off0: float = (a.focus as Vector3).distance_to(cell)
	for i in 4:
		a._zoom(at, 0.88)
	t.check(a.dist < d0 and (a.focus as Vector3).distance_to(cell) < off0 - 0.05, "the wheel draws in toward it (%.2f m from it, was %.2f)" % [(a.focus as Vector3).distance_to(cell), off0])
	# Flown on W for a quarter of a second: across less of the view than the forge's crosses.
	var c0: Vector3 = a.cam.global_position
	var view_h: float = 2.0 * float(a.dist) * tan(deg_to_rad(a.cam.fov * 0.5))
	Input.action_press("va_forward")
	var el := 0.0
	for i in 30:
		await get_tree().process_frame
		el += get_process_delta_time()
	Input.action_release("va_forward")
	var rate: float = a.cam.global_position.distance_to(c0) / maxf(1e-3, el)
	t.check(rate / view_h < 0.95, "W crosses %.2f of the view a second (the forge's: 0.96)" % (rate / view_h))
	# A Turn goes round him over a few frames.
	var o0: float = a.orbit.x
	a.turn_left += ArmourForge.TURN
	await get_tree().process_frame
	var o1: float = a.orbit.x
	for i in 60:
		await get_tree().process_frame
	t.check(o1 - o0 < ArmourForge.TURN * 0.5 and absf(a.orbit.x - o0 - ArmourForge.TURN) < 0.01, "Turn goes round him smoothly (%.2f after a frame, %.2f in all)" % [o1 - o0, a.orbit.x - o0])
	a.queue_free()
	pi_.queue_free()

## The fight's HUD never stands over the forge (back from trying a weapon in the arena it came up
## over it and took the keys): hidden while a forge is open, back when it goes, a pause or not.
func test_the_hud_keeps_off_the_forge() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3})
	var hud := Hud.new(m)
	add_child(hud)
	await get_tree().process_frame
	t.check(hud.visible, "the HUD is up in the fight")
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.free_build = true
	f.open(Data.preset("gladius").duplicate(true), 0, func(_d, _c): pass)
	get_tree().paused = true
	for i in 3:
		await get_tree().process_frame
	t.check(not hud.visible, "hidden while the forge is open, the game paused")
	get_tree().paused = false
	f.queue_free()
	for i in 3:
		await get_tree().process_frame
	t.check(hud.visible, "and back when the forge goes")
	hud.queue_free()
	m.queue_free()

## The forge says what he has and what the weapon costs, nothing more (user: the breakdown was
## more than anyone could follow), or how much is missing.
func test_the_price_is_spelled_out() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.scratch = true
	f.open(Data.preset("gladius").duplicate(true), 1000, func(_d, _c): pass)
	await get_tree().process_frame
	var d: Dictionary = f._design_now()
	var txt: String = f.price_text(d)
	var pay := Arms.design_price(d)
	t.check(txt.contains("You have 1000") and txt.contains("this costs %d" % pay), "what he has and what it costs (%s)" % txt.replace("\n", " / "))
	t.check(not txt.contains("\n"), "on one line")
	f.purse = 3
	txt = f.price_text(d)
	t.check(txt.contains("%d more needed" % (pay - 3)), "short of it, how much more (%s)" % txt.replace("\n", " / "))
	f.queue_free()

## A sharp block faces the way it is put on (out from the face clicked), R turns it, the way is
## kept in the design, and the weapon in the arena is drawn so: even a lone edge sticking out
## (whose shape alone said nothing, and it stayed a plain cube) is a wedge facing out.
func test_a_sharp_block_faces_the_way_it_was_put_on() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.free_build = true
	var stick := {"name": "stick", "voxels": [[0, 0, 0, "wood", "grip"], [0, 1, 0, "wood", "grip"], [0, 2, 0, "wood", "grip"], [0, 3, 0, "iron", "blunt"]]}
	f.open(stick, 0, func(_d, _c): pass)
	await get_tree().process_frame
	f.mirror = false
	f.mirror_z = false
	f.mat = "steel"
	f.job = "edge"
	f._place([Vector3i(1, 3, 0)], ForgeLib.face_index(Vector3i(1, 0, 0)), Vector3i(1, 3, 0))
	t.eq(f._face(Vector3i(1, 3, 0)), 0, "put on the right face, the edge faces right")
	var code := VoxelPart.taper_code({Vector3i(0, 3, 0): "blunt", Vector3i(1, 3, 0): "edge"}, Vector3i(1, 3, 0), 0)
	t.check(code != 0 and (code & 1) != 0, "drawn as a wedge facing right (code %d)" % code)
	f.turn_face(Vector3i(1, 3, 0))
	t.eq(f._face(Vector3i(1, 3, 0)), 1, "R turns it to the next way")
	var d: Dictionary = f._design_now()
	var v: Array = d.voxels.filter(func(x): return int(x[0]) == 1 and int(x[1]) == 3)[0]
	t.eq(ForgeLib.face_of(v), 1, "and the way is kept in the design")
	var w := Weapon.new()
	add_child(w)
	w.setup(d)
	var i: int = w.vox.find(v)
	t.check(i >= 0 and (w.taper[i] & 2) != 0, "the weapon in the arena is drawn facing that way")
	w.queue_free()
	f.queue_free()

## R at the anvil, the whole way: the mouse over a sharp block (it is haloed: it is the one R turns),
## the key pressed (on a keyboard whose layout says another letter there: the other keys at the anvil
## go by their place), and the block turns, the block the mirror made of it with it.
func test_r_turns_the_block_under_the_mouse_and_its_mirror() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.free_build = true
	var stick := {"name": "stick", "voxels": [[0, 0, 0, "wood", "grip"], [0, 1, 0, "wood", "grip"], [0, 2, 0, "wood", "grip"], [0, 3, 0, "iron", "blunt"]]}
	f.open(stick, 0, func(_d, _c): pass)
	f._show_mode("voxels")
	await get_tree().process_frame
	f.mirror = true
	f.mirror_z = false
	f.mat = "steel"
	f.job = "edge"
	var right := Vector3i(1, 3, 0)
	var left := Vector3i(-1, 3, 0)
	f._place(f._mirrored([right]), ForgeLib.face_index(Vector3i(1, 0, 0)), right)
	t.eq(f._face(right), 0, "put on the right face, the edge faces right")
	t.eq(f._face(left), 1, "and the one the mirror made, left")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var px: Vector2 = f.cam.unproject_position(Vector3(right) * Data.weapon_voxel)
	var mv := InputEventMouseMotion.new()
	mv.position = px
	f._on_view_input(mv)
	var a: Dictionary = f._aim(px)
	t.eq(a.get("hit"), right, "the mouse is on the block")
	t.check(f.turn_ghost.visible and f.turn_ghost.position.distance_to(Vector3(right) * Data.weapon_voxel) < 1e-4, "which is haloed")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_UNKNOWN
	key.physical_keycode = KEY_R
	f._unhandled_key_input(key)
	t.eq(f._face(right), 1, "R turns it to the next way")
	t.eq(f._face(left), 0, "and the block the mirror made of it turns the mirrored way")
	# Off the weapon, or on a block that does not turn, no halo, and R says so.
	var haft: Vector2 = f.cam.unproject_position(Vector3(0, 1, 0) * Data.weapon_voxel)
	mv = InputEventMouseMotion.new()
	mv.position = haft
	f._on_view_input(mv)
	t.check(not f.turn_ghost.visible, "no halo on a block that does not turn")
	f.queue_free()

## A block of a ready-made weapon has no way set: it is drawn as the weapon's shape has it, and R
## turns it from there, so that the first press shows (it turned it to the way it already faced).
func test_the_first_r_on_a_ready_made_edge_changes_what_is_seen() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.free_build = true
	f.open(Data.preset("gladius").duplicate(true), 0, func(_d, _c): pass)
	f._show_mode("voxels")
	f.mirror = false
	f.mirror_z = false
	await get_tree().process_frame
	var tried := 0
	for k in f.cells.keys():
		if tried >= 4 or not f._is_sharp(k) or f._face(k) >= 0:
			continue
		var look: int = f._look_face(k)
		if look < 0:
			continue
		tried += 1
		f.turn_face(k)
		t.check(f._face(k) >= 0 and f._face(k) != look, "%s faced %d as drawn, and R turns it to %d" % [str(k), look, f._face(k)])
	t.check(tried >= 1, "(some edge of the gladius has a way it is drawn facing: %d tried)" % tried)
	f.queue_free()

## What he has and what the job costs are always in sight, in the panel (not over the view, where it
## hid the tools: user); it follows every change.
func test_the_price_is_always_in_sight() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.scratch = true
	f.open(Data.preset("gladius").duplicate(true), 1000, func(_d, _c): pass)
	await get_tree().process_frame
	var pay := Arms.design_price(f._design_now())
	t.check(f.price_badge != null and f.price_badge.get_parent().visible, "a price badge in the panel")
	var tools_box: Rect2 = f.tool_bar.get_global_rect()
	t.check(not f.price_badge.get_parent().get_global_rect().intersects(tools_box), "and it is nowhere near the tools over the anvil")
	t.check(f.price_badge.text.contains("You have 1000") and f.price_badge.text.contains("This costs %d" % pay), "it says what he has and what it costs (%s)" % f.price_badge.text)
	t.eq(f.price_badge.get_parent().mouse_filter, Control.MOUSE_FILTER_IGNORE, "it never gets in the way of a click")
	f.purse = 3
	f._update_texts()
	t.check(f.price_badge.text.contains("more needed"), "short of money, it says so (%s)" % f.price_badge.text)
	f.queue_free()

## Sharpness is only for Cut and Stab blocks: a weapon with none has no slider, only a note; its
## price does not move with it. A keener blade costs more at every step, never by jumps of nothing.
func test_sharpness_only_where_there_is_an_edge() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	var mace := {"name": "mace", "kind": "weapon", "sharpness": 0.8, "voxels": [[0, 0, 0, "wood", "grip"], [0, 1, 0, "wood", "grip"], [0, 2, 0, "iron", "blunt"], [0, 3, 0, "iron", "blunt"]]}
	f.open(mace, 1000, func(_d, _c): pass)
	await get_tree().process_frame
	f.job = "blunt"
	f._show_mode("voxels")   # shaping by hand, where the sharpness is set
	var row_seen := false
	var note_seen := false
	for c in f.mode_box.get_children():
		if c.has_meta("sharp_row"):
			row_seen = c.visible
		if c.has_meta("sharp_none"):
			note_seen = c.visible
	t.check(not row_seen and note_seen, "a Crush weapon: no sharpness slider (%s), a note instead (%s)" % [row_seen, note_seen])
	var blunt := mace.duplicate(true)
	blunt.sharpness = 0.1
	t.eq(Arms.value(blunt), Arms.value(mace), "and its price does not hang on the sharpness")
	f.queue_free()
	var blade := {"kind": "weapon", "sharpness": 0.0, "voxels": [[0, 0, 0, "wood", "grip"]]}
	for y in range(1, 13):
		blade.voxels.append([0, y, 0, "steel", "edge"])
	var last := -1
	var steps_up := 0
	for k in range(0, 21):
		blade.sharpness = k / 20.0
		var v := Arms.value(blade)
		t.check(v >= last, "never cheaper for keener (%d%%: %d after %d)" % [k * 5, v, last])
		if v > last:
			steps_up += 1
		last = v
	t.check(steps_up >= 12, "the price climbs with the sharpness, step by step (%d of 20 steps)" % steps_up)

## The training stick takes blades: a Cut block put on it goes on at the smith's price, and as
## the stick was honed to nothing the smith hones the new edge to a working one (else it would
## cut nothing); the price says so.
func test_the_starting_stick_takes_a_blade() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.open(Arms.empty().main.duplicate(true), 20, func(_d, _c): pass)
	await get_tree().process_frame
	f._show_mode("voxels")
	f.mirror = false
	f.mirror_z = false
	f.mat = "iron"
	f.job = "edge"
	var top := -99
	for k in f.cells:
		top = maxi(top, k.y)
	var n: int = f.cells.size()
	f._place([Vector3i(1, top, 0), Vector3i(1, top - 1, 0), Vector3i(1, top - 2, 0)], 0, Vector3i(1, top, 0))
	t.eq(f.cells.size(), n + 3, "three Cut blocks on the stick")
	t.check(float(f.design.sharpness) >= 0.5, "honed to a working edge (%.2f)" % float(f.design.sharpness))
	var d: Dictionary = f._design_now()
	t.check(float(ForgeLib.compute_stats(d).get("cut", 0.0)) > 0.0 or ForgeLib.three_bars(ForgeLib.compute_stats(d)).damage > 0.0, "and it cuts")
	t.check(f._price_now()[0] > 3, "the honing is in the price (%d)" % f._price_now()[0])
	t.check(f._price_now()[0] <= 20, "within the starting purse")
	f.queue_free()

## A weapon built at the anvil can be made for the off hand, in the campaign and in training:
## with a sword in the main hand it goes in the off hand, the sword stays; the old off-hand
## piece is traded in; a two-handed one still takes both; and in a fight the man holds it in
## his left hand as a weapon, not a shield.
func test_a_forged_weapon_can_go_in_the_off_hand() -> void:
	var dag: Dictionary = Data.preset("dagger").duplicate(true)
	dag.name = "Forged dirk"
	var a := Arms.sanitize({"main": Data.preset("gladius").duplicate(true), "off": null})
	var r := Arms.buy_design(a, dag, "", -1, "L")
	t.check(r.get("side") == "L", "made for the off hand it goes in the off hand (%s)" % str(r.get("side")))
	t.check(String(r.arms.main.get("name", "")) == String(Data.preset("gladius").name), "and the sword stays in the main hand")
	var st := Arms.sanitize({"main": Data.preset("gladius").duplicate(true), "off": Data.preset("roundShield").duplicate(true)})
	var r2 := Arms.buy_design(st, dag, "", -1, "L")
	t.check(r2.get("side") == "L" and r2.get("sold", []) == ["L"] and int(r2.get("trade_in", 0)) > 0, "the shield there is traded in for it (sold %s, trade in %d)" % [str(r2.get("sold")), int(r2.get("trade_in", 0))])
	var two: Dictionary = Data.preset("longsword").duplicate(true)
	var r3 := Arms.buy_design(a, two, "", -1, "L")
	t.check(r3.get("side") == "L" and String(r3.arms.main.get("name", "")) == String(Data.preset("gladius").name), "a two-handed one made for the off hand goes there too, beside the sword (%s)" % str(r3.get("side")))
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3, "loadout": {"main": "gladius", "off": r.arms.off}})
	for i in 30:
		await get_tree().physics_frame
	var f: Fighter = m.me.f
	var lw = f.weapons.get("L")
	t.check(lw != null and not lw.is_shield and String(lw.design.get("name", "")) == "Forged dirk", "in the fight he holds it in his off hand as a weapon (%s)" % (String(lw.design.get("name", "")) if lw else "nothing"))
	m.queue_free()


## "Try it in the arena" from the forge: a line at the top keeps the weapon's score (its hits, the
## last blow and the best, the limbs off), Esc goes straight back to the forge, and the forge
## shows what the weapon did there until the next try.
func test_a_weapon_tried_in_the_arena_brings_its_score_back() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	add_child(menu)
	await get_tree().process_frame
	menu._workshop_forge()
	await get_tree().process_frame
	var f = null
	for c in menu.get_children():
		if c.has_method("show_try_result"):
			f = c
	t.check(f != null, "the forge is open")
	if f == null:
		menu.queue_free()
		return
	t.check(not f.try_result.visible, "nothing tried yet, nothing shown")
	menu.try_from_forge(f, Data.preset("gladius").duplicate(true), "gladiator", false, "A gladiator")
	for i in 10:
		await get_tree().physics_frame
	t.check(menu.match_ != null and menu.try_label != null, "a bout, and the score line at the top")
	if menu.match_ == null or menu.try_label == null:
		menu.queue_free()
		return
	var me: Fighter = menu.match_.me.f
	var foe: Fighter = menu.match_.enemies()[0].f
	menu._try_on_hit({"attacker": me, "weapon": me.weapons.R, "char": foe, "res": {"dmg": 31.0, "severed": [foe.by_name.forearmL]}, "killed": false})
	menu._try_on_hit({"attacker": me, "weapon": me.weapons.R, "char": foe, "res": {"dmg": 12.0, "severed": []}, "killed": false})
	menu._try_on_hit({"attacker": foe, "weapon": null, "char": me, "res": {"dmg": 50.0}, "killed": false})
	t.check(menu.try_label.text.begins_with("2 hits · last blow 12 · best 31 · 1 limbs off"), "his blows counted, not the foe's: %s" % menu.try_label.text)
	# The line is one line each, a panel wider than it is tall under the foe's plate, not a strip a letter wide down the whole screen (user: a column of single letters).
	await get_tree().process_frame
	await get_tree().process_frame
	var line := menu.try_label.get_parent().get_parent() as Control
	t.check(line != null and line.size.x > 3.0 * line.size.y and line.size.y < 150.0, "the line is a small panel, not a strip (%s)" % str(line.size if line else Vector2.ZERO))
	t.check(menu.try_label.size.x > 200.0 and menu.try_label.size.y < 40.0, "its score on one line (%s)" % str(menu.try_label.size))
	t.check(line != null and line.get_global_rect().position.y >= 90.0, "and under the plate of the foe at the top (%.0f)" % (line.get_global_rect().position.y if line else 0.0))
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	menu._unhandled_input(esc)
	await get_tree().process_frame
	t.check(menu.forge_trying == null and menu.pause_layer == null and f.visible, "Esc: straight back to the forge, no pause menu")
	t.check(f.try_result.visible and f.try_result.text.contains("31") and f.try_result.text.contains("A gladiator"), "and the forge shows what it did: %s" % f.try_result.text)
	f.queue_free()
	menu.queue_free()
	get_tree().paused = false
	await get_tree().process_frame

## The material swatches of the block's stuff are all in the panel (user: Lead lay off the screen): in every language, a kind's swatches wrap at the panel's edge instead of running out of it,
## and no kind's row is wider than one swatch at the least, so the panel is never made wider to take it.
func test_every_material_swatch_fits_the_panel() -> void:
	var was := Loc.code()
	for lang in ["en", "de", "ru", "fr", "ja", "es"]:
		Loc.apply(lang)
		var f = load("res://scripts/ui/forge.gd").new()
		add_child(f)
		f.free_build = true
		f.open(Data.preset("gladius").duplicate(true), 0, func(_d, _c): pass)
		f.job = "blunt"
		f._show_mode("voxels")
		for i in 3:
			await get_tree().process_frame
		var scroll: ScrollContainer = null
		var n: Node = f.mode_box
		while n != null and not (n is ScrollContainer):
			n = n.get_parent()
		scroll = n as ScrollContainer
		var swatches := []
		var stack := [f.mode_box]
		while not stack.is_empty():
			var c: Node = stack.pop_back()
			for k in c.get_children():
				stack.append(k)
			if c is Button and c.get_parent() != null and c.get_parent().get_parent() is GridContainer and (c.get_parent().get_parent() as GridContainer).columns == 2:
				swatches.append(c)
		t.check(scroll != null and swatches.size() == 11, "%s: the panel and its eleven swatches (%d)" % [lang, swatches.size()])
		var rows := {}
		for b in swatches:
			rows[(b as Node).get_parent()] = true
		for row in rows:
			t.check(row is HFlowContainer and (row as Control).get_combined_minimum_size().x < 150.0, "%s: a kind's swatches wrap (a row of %d wants %.0f px)" % [lang, row.get_child_count(), (row as Control).get_combined_minimum_size().x])
		if scroll != null:
			var edge := scroll.get_global_rect().end.x
			var out := swatches.filter(func(b): return (b as Control).get_global_rect().end.x > edge + 1.0 or (b as Control).get_global_rect().position.x < scroll.get_global_rect().position.x - 1.0)
			t.check(out.is_empty(), "%s: every swatch inside the panel (%d outside it, right edge %.0f: %s)" % [lang, out.size(), edge, str(out.map(func(b): return "%s %.0f" % [b.text, (b as Control).get_global_rect().end.x]))])
		f.queue_free()
		await get_tree().process_frame
	Loc.apply(was)

## Quick start offers the smith's wares (user: the same weapons there as at the smith's), each on the anvil as he makes it, with the twists that go on a weapon as it stands.
func test_quick_start_offers_the_smiths_wares_as_he_makes_them() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.free_build = true
	f.open(Data.preset("gladius").duplicate(true), 0, func(_d, _c): pass)
	f._show_mode("cards")
	await get_tree().process_frame
	var names := []
	var stack := [f.mode_box]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		for k in c.get_children():
			stack.append(k)
		if c is Button and (c as Button).toggle_mode:
			names.append((c as Button).text)
	t.check(Arms.bases().size() >= 16, "the smith sells %d wares" % Arms.bases().size())
	for w in Arms.bases():
		t.check(names.has(Loc.t(String(w.name))), "Quick start has the smith's %s" % w.name)
	t.check(names.has("Something silly") and names.size() == Arms.bases().size() + 1, "and Something silly with them, nothing else (%d buttons)" % names.size())
	t.check(not names.has("Spatha") and not names.has("Throwing axe"), "the row of simple bases is gone (user)")
	var kept := false
	var stack2 := [f.mode_box]
	while not stack2.is_empty():
		var c2: Node = stack2.pop_back()
		for k2 in c2.get_children():
			stack2.append(k2)
		if c2 is Label and (c2 as Label).text.begins_with("or a simple one"):
			kept = true
	t.check(not kept, "and so is the line that told of it")
	var in_grid := {}
	for c3 in f.mode_box.find_children("*", "Button", true, false):
		if c3.text == "Something silly" or c3.text == Loc.t(String(Arms.bases()[0].name)):
			in_grid[c3.text] = c3.get_parent()
	t.check(in_grid.size() == 2 and in_grid.values()[0] == in_grid.values()[1], "Something silly stands in the one grid with the wares")
	for w in Arms.bases():
		var key: String = w.key
		f._pick_base(ForgeLib.WARE_PREFIX + key)
		var want: Dictionary = Data.preset(key)
		t.check(f.cells.size() == (want.voxels as Array).size() and f.name_edit.text == String(want.name), "%s: the smith's own on the anvil (%d blocks of %d, %s)" % [key, f.cells.size(), (want.voxels as Array).size(), f.name_edit.text])
		t.check(f.dealt.size() >= 1 and f.dealt.all(func(k): return ForgeLib.WARE_TWISTS.has(k) and ForgeLib.mod_fits(k, String(ForgeLib.WARE_FAMILY[key]))), "%s: twists that go on it as it is (%s)" % [key, str(f.dealt)])
	f._pick_base("w:trident")
	if f.dealt.has("razor"):
		f._toggle_pick("razor")
		t.check(f.design.has("sharpness") and is_equal_approx(float(f.design.sharpness), 1.0), "a twist picked goes on the weapon on the anvil (%s)" % str(f.picks))
	f._pick_base("silly")
	t.check(not ForgeLib.is_ware(f.base_key) and f.dealt.size() >= 3 and f.cells.size() > 4, "and Something silly deals its twists on a weapon (%s)" % str(f.dealt))
	f._show_mode("cards")
	await get_tree().process_frame
	var lit := []
	for c4 in f.mode_box.find_children("*", "Button", true, false):
		if (c4 as Button).toggle_mode and (c4 as Button).button_pressed and not String(c4.text).contains("  "):
			lit.append(c4.text)
	t.check(lit == ["Something silly"], "and it is the one lit (%s)" % str(lit))
	f.queue_free()
	await get_tree().process_frame

## The panel rebuilt again and again (a base, a card, Deal again) must not keep its old tools beside the new for the
## rest of the frame: the scroll saw the height doubled, its bar came and went with the width, and the lines under
## it wrapped and unwrapped until the layout queue ran over (the lesson's walk, with Something silly lit).
func test_rebuilding_the_panel_takes_the_old_tools_out_at_once() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.free_build = true
	f.workshop = true
	f.open(Data.preset("gladius"), 0, func(_d, _c): pass)
	f._pick_base("silly")
	await get_tree().process_frame
	var n: int = f.mode_box.get_child_count()
	var h: float = f.mode_box.get_combined_minimum_size().y
	for i in 5:
		f._show_mode("cards")
	t.check(f.mode_box.get_child_count() == n, "five rebuilds in one frame leave as many tools as one (%d of %d)" % [f.mode_box.get_child_count(), n])
	t.check(f.mode_box.get_children().all(func(c): return not c.is_queued_for_deletion()), "none of them is waiting to be thrown out")
	for i in 40:
		f._show_mode("cards")
		await get_tree().process_frame
	await get_tree().process_frame
	t.check(f.mode_box.get_child_count() == n and absf(f.mode_box.get_combined_minimum_size().y - h) < 1.0, "forty more, a frame each: the same panel (%d tools, %.0f tall)" % [f.mode_box.get_child_count(), f.mode_box.get_combined_minimum_size().y])
	f.queue_free()
	await get_tree().process_frame

func test_twists_on_a_ware_change_only_what_can_be_changed() -> void:
	var base: Dictionary = Data.preset("trident")
	var plain := ForgeLib.build_from_ware("trident", [])
	t.check(plain.voxels.size() == base.voxels.size() and plain.name == "Trident" and not plain.has("stats"), "no twist: the trident as it is (%d blocks, %s)" % [plain.voxels.size(), plain.name])
	var razor := ForgeLib.build_from_ware("trident", ["razor"])
	t.check(is_equal_approx(float(razor.sharpness), 1.0) and razor.voxels.size() == base.voxels.size() and String(razor.name).begins_with("Razor"), "razor: the keenest edge, the same blocks (%s, %.2f)" % [razor.name, float(razor.sharpness)])
	var two := ForgeLib.build_from_ware("gladius", ["twoHanded", "serrated"])
	t.check(bool(two.twoHanded) and bool(two.get("serrated", false)), "two hands and teeth are what it is marked with")
	var gold := ForgeLib.build_from_ware("mace", ["gold"])
	var iron_left: int = gold.voxels.filter(func(v): return v[3] == "iron").size()
	var gold_n: int = gold.voxels.filter(func(v): return v[3] == "gold").size()
	var wood_n: int = gold.voxels.filter(func(v): return v[3] == "wood").size()
	t.check(iron_left == 0 and gold_n >= 80 and wood_n == 15, "gold: the iron head is gold, the wooden handle stays (%d gold, %d iron, %d wood)" % [gold_n, iron_left, wood_n])
	var arrows := ForgeLib.build_from_ware("bow", ["fireArrows"])
	t.check(String(arrows.get("gem", "")) == "fire", "a bow's fire arrows")
	t.check(ForgeLib.build_from_ware("gladius", ["longer", "heavyHead", "spikes"]).voxels.size() == Data.preset("gladius").voxels.size(), "a twist that reshapes (longer, heavier, spiked) is not put on one")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for w in Arms.bases():
		var key: String = w.key
		var deal := ForgeLib.deal_ware_twists(key, rng)
		t.check(deal.size() >= 1 and deal.all(func(k): return ForgeLib.WARE_TWISTS.has(k)), "%s: dealt only twists that go on it (%s)" % [key, str(deal)])
		var d := ForgeLib.build_from_ware(key, deal.slice(0, 2))
		t.check(ForgeLib.compute_stats(d).hasGrip and d.voxels.size() == Data.preset(key).voxels.size(), "%s with %s is a weapon you can hold" % [key, str(deal.slice(0, 2))])

## The durability bar beside the four (user: how long a weapon lasts): the harder its stuff the
## longer, a brittle one shatters, a tiny one has little to lose before it is spent.
func test_the_durability_bar_follows_what_it_is_made_of() -> void:
	var dur := func(d: Dictionary) -> float: return ForgeLib.durability_bar(d)
	var made := func(stuff: String) -> Dictionary:
		var d := Data.preset("gladius").duplicate(true)
		d.voxels = (d.voxels as Array).map(func(v): return [v[0], v[1], v[2], stuff if String(v[4]) != "grip" else v[3], v[4]])
		return d
	t.check(dur.call(made.call("steel")) > dur.call(made.call("bronze")) and dur.call(made.call("bronze")) > dur.call(made.call("bone")) and dur.call(made.call("bone")) > dur.call(made.call("wood")), "steel outlasts bronze, bronze bone, bone wood")
	t.check(dur.call(made.call("ice")) < dur.call(made.call("iron")) * 0.5, "ice, hard as it is, shatters")
	t.check(dur.call(Data.preset("longsword")) > dur.call(Data.preset("spear")) and dur.call(Data.preset("spear")) > dur.call(Data.preset("fish")), "a steel sword outlasts a spear on a wooden haft, and that a fish")
	t.check(dur.call(Data.preset("longsword")) > dur.call(Data.preset("dagger")), "a little dagger has less to lose than a sword of the same steel")
	for k in Data.presets:
		var b: float = dur.call(Data.preset(k))
		t.check(b >= 0.0 and b <= 1.0, "%s on the bar's scale (%.2f)" % [k, b])

## The smith's showcase shows a weapon by five bars: the forge's four and how long it lasts.
func test_the_five_bars_are_the_four_and_the_durability() -> void:
	for k in ["gladius", "warhammer", "spear", "dagger"]:
		var d := Data.preset(k)
		var four := ForgeLib.three_bars(ForgeLib.compute_stats(d))
		var five := ForgeLib.five_bars(d)
		t.eq(five.size(), 5, "%s: five bars" % k)
		var same := true
		for b in four:
			same = same and is_equal_approx(float(five[b]), float(four[b]))
		t.check(same, "%s: the first four are the forge's" % k)
		t.check(is_equal_approx(float(five.durability), ForgeLib.durability_bar(d)), "%s: the fifth is how long it lasts" % k)
