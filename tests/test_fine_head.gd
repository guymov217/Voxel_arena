extends Node
## The fine head (FineHead): the new look draws a man's head in voxels a third the size of his
## own, over them, so his face is a face and not a box (user: the faces looked like the block
## game's; voxels still, but a man's). Drawing only: the head's own voxels are what is hit, cut and
## bled, and the fine ones go with them; the old looks keep their own heads.

var t

func _world() -> TestWorld:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	return w

func _man(w: TestWorld, style: String, at := Vector3(0, 1.2, 0), faces := []) -> Fighter:
	Physique.forced = style
	var f := w.fighter(at, 0.0, {}, {"skin": 0xc68e5e})
	if not faces.is_empty():
		f.face_ids = faces
		Physique.dress(f, style)
	Physique.forced = ""
	for p in f.parts:
		p.freeze = true
	return f

func test_the_new_look_draws_a_fine_head() -> void:
	var w := _world()
	var f := _man(w, "human")
	var h: VoxelPart = f.head
	if not t.check(not h.fine.is_empty(), "the new look's man has a fine head over his own"):
		return
	var cells: Array = h.fine.cells
	t.check(cells.size() > 2000, "a face sculpted in thousands of fine voxels (%d)" % cells.size())
	var par: PackedInt32Array = h.fine.par
	var over := 0
	for s in par.size():
		if par[s] >= 0:
			over += 1
	t.eq(over, cells.size(), "each fine voxel lies over one of the head's own, and goes with it")
	var hid := 0
	var hd: PackedByteArray = h.fine.hid
	for i in hd.size():
		if hd[i] == 1:
			hid += 1
	t.check(hid > 0 and hid < h.fx.size(), "the head's own shell is not drawn under it, the inside and the neck are (%d of %d hidden)" % [hid, h.fx.size()])
	t.eq(h.fx.size(), h.shape_xf.size(), "every voxel of the head still there for every blow")
	var limit := h.mm.visible_instance_count
	if not t.check(limit > 0 and limit < h.mm.instance_count, "the masked tail is no longer submitted"):
		return
	t.eq(h.mm.instance_count, h.fx.size(), "the coarse head keeps all original slot IDs")
	t.eq(hd[limit - 1], 0, "the last unmasked voxel still draws")
	var hidden := true
	for i in range(limit, h.mm.instance_count):
		hidden = hidden and hd[i] == 1 and h.drawn_xf(i).basis == Basis.from_scale(Vector3.ZERO)
	t.check(hidden, "only permanently collapsed coarse cells are omitted")
	var tail := h.mm.instance_count - 1
	h.remove_voxels([tail])
	h.restore_voxels([tail])
	t.eq(h.alive[tail], 1, "a voxel outside the draw range can still be restored")
	t.eq(h.drawn_xf(tail).basis, Basis.from_scale(Vector3.ZERO), "the fine look still masks it after repair")
	Physique.dress(f, "classic")
	t.check(h.fine.is_empty(), "the classic blocks take it off")
	t.eq(h.shape_xf.size(), 0, "and draw the head's own voxels as they were")
	t.eq(h.mm.visible_instance_count, -1, "all original coarse slots draw again")
	t.eq(h.drawn_xf(tail).basis, Basis(), "the restored voxel appears in the classic look")
	Physique.dress(f, "strong")
	t.check(h.fine.is_empty(), "the strong gladiators keep their own heads")
	Physique.dress(f, "human")
	t.check(not h.fine.is_empty(), "the new look puts it back")
	t.eq(h.mm.visible_instance_count, limit, "the same range is masked when redressed")

func test_his_choices_are_drawn_fine() -> void:
	var w := _world()
	var f := _man(w, "human", Vector3(0, 1.2, 0), ["eyes_blue", "mouth_grin"])
	var h: VoxelPart = f.head
	if not t.check(not h.fine.is_empty(), "a fine head"):
		return
	t.check((h.fine.look.iris as Color).is_equal_approx(Physique.BLUE), "his blue eyes")
	var own: PackedColorArray = h.fine.own
	var cells: Array = h.fine.cells
	var iris := 0
	var blue := 0
	for s in cells.size():
		if int(cells[s][3]) == FineHead.IRIS:
			iris += 1
			# (Its colour: what a fine voxel's alpha holds is the way its skin faces, FineSmooth.)
			if Color(own[s], 1.0).is_equal_approx(Physique.BLUE):
				blue += 1
	t.check(iris > 0 and blue == iris, "every iris voxel blue (%d of %d)" % [blue, iris])
	var grin: Dictionary = h.fine.get("paint", {})
	t.check(grin.size() > 0, "his grin drawn on the fine face (%d voxels)" % grin.size())
	# A blink and a grimace drawn there too, and gone again.
	FineHead.mood(h, true, false, 0)
	var shut: Dictionary = h.fine.paint
	t.check(shut.size() > grin.size(), "his eyes shut on it (%d voxels)" % shut.size())
	FineHead.mood(h, false, false, 0)
	t.eq((h.fine.paint as Dictionary).size(), grin.size(), "and open again")

## What a mood or a word paints on a face is the face's own pieces with the mood over them where
## it draws (FineHead._state_paint, worked out without going over the pieces again): the same,
## fine voxel for fine voxel, as every piece of the face gone over in that mood (_mark), for
## every mood and every mouth, on a plain face and on painted ones.
func test_a_mood_paints_over_the_faces_own_pieces() -> void:
	var w := _world()
	var x := 0.0
	var states := 0
	var marks := 0
	var mooded := 0
	var off := 0
	for faces in [["none"], ["eyes_blue", "mouth_grin"], ["eyes_angry", "mouth_gap"], ["eyes_wink", "eyes_scar"], ["eyes_mad", "mouth_gold"], ["eyes_side"], ["eyes_wide", "eyes_tired"]]:
		var f := _man(w, "human", Vector3(x, 1.2, 0), faces)
		x += 3.0
		var h: VoxelPart = f.head
		if not t.check(not h.fine.is_empty() and h.fine.has("front"), "a fine head (%s)" % ", ".join(faces)):
			continue
		var fine: Dictionary = h.fine
		var tp := FineHead.template()
		var res := int(tp.res)
		var cx := float(h.grid.x * res) * 0.5
		var cy := float(h.grid.y * res) * 0.5
		var plain: Dictionary = FineHead._state_paint(h, 0, 0)
		for mood in [0, 1, 2, 3, 6, 7]:
			for talk in 4:
				var got: Dictionary = FineHead._state_paint(h, mood, talk)
				var want := {}
				for key in fine.front:
					var s: int = fine.front[key]
					var col = FineHead._mark(int(fine.cells[s][3]), float(key.x) + 0.5 - cx, float(key.y) + 0.5 - cy, float(tp.eye[0]), float(tp.eye[1]), fine.look.ids, mood, talk, fine.look)
					if col != null:
						want[s] = col
				states += 1
				marks += want.size()
				if got.size() != want.size():
					off += 1
				for s in want:
					if not got.has(s) or got[s] != want[s]:
						off += 1
					elif not plain.has(s) or plain[s] != want[s]:
						mooded += 1
	t.check(states >= 150 and marks > 5000 and mooded > 1000, "moods and mouths on plain and painted faces (%d of them: %d fine voxels painted, %d of them by the mood)" % [states, marks, mooded])
	t.eq(off, 0, "a mood over the face's own pieces paints what going over every piece in that mood paints")

## Your gladiator's face as he likes it, serious or silly (user): the colour of his hair and of his
## eyes, and his face's paint and scars, each drawn on the fine face and in the classic look; and
## the room takes them from a guest.
func test_hair_eyes_and_face_paint_as_he_chose() -> void:
	var w := _world()
	var plain := _man(w, "human", Vector3(0, 1.2, 0), ["none"])
	var base := (plain.head.fine.get("paint", {}) as Dictionary).size()
	var f := _man(w, "human", Vector3(3, 1.2, 0), ["hc_ginger", "iris_green"])
	var h: VoxelPart = f.head
	t.check((h.fine.look.hair as Color).is_equal_approx(Physique.HAIR_DYES.hc_ginger), "his hair the ginger he chose")
	t.check((h.fine.look.iris as Color).is_equal_approx(Physique.IRISES.iris_green), "his eyes the green he chose")
	t.check(not bool(h.fine.look.bald), "a dyed crown is never read as a shaved one")
	var blond := _man(w, "human", Vector3(6, 1.2, 0), ["hc_platinum"])
	t.check(not bool(blond.head.fine.look.bald), "nor a platinum one on a fair skin")
	var x := 9.0
	var silent := []
	for id in Physique.FACES:
		if not String(id).begins_with("face_") or id == "face_stubble":
			continue
		var g := _man(w, "human", Vector3(x, 1.2, 0), [id])
		x += 3.0
		if (g.head.fine.get("paint", {}) as Dictionary).size() <= base:
			silent.append(id)
		t.check(not Physique.face_marks(String(id)).is_empty(), "%s drawn in the classic look too" % id)
	t.check(silent.is_empty(), "every face paint and scar drawn on the fine face (%s)" % ", ".join(silent))
	var st := _man(w, "human", Vector3(x, 1.2, 0), ["face_stubble"])
	t.eq(int(st.head.fine.look.beard), 7, "stubble on his jaw")
	# A guest's look: every slot of it taken, nothing that is not one.
	var menu = load("res://scripts/ui/menu.gd").new()
	var all := []
	for k in menu.LOOK_SLOTS:
		all.append(menu.LOOK_SLOTS[k][1])
	var pk: Dictionary = menu.peer_look({"look": all + ["hc_fake", 7]})
	t.eq((pk.armor as Array).size(), all.size(), "a guest's whole look taken, a slot each, nothing else")
	menu.free()

## The nose he chose (Your gladiator): each of the template's noses drawn on the face in place of
## its own broad one, and nothing but the nose changes (user: the veteran's face for every man, his
## nose his own to pick).
func test_the_nose_he_chose() -> void:
	var w := _world()
	var base: Array = _man(w, "human", Vector3(0, 1.2, 0), ["none"]).head.fine.cells
	var a := {}
	for c in base:
		a[Vector3i(int(c[0]), int(c[1]), int(c[2]))] = true
	var x := 3.0
	for nm in ["straight", "roman", "broken", "small"]:
		var f := _man(w, "human", Vector3(x, 1.2, 0), ["nose_" + nm])
		x += 3.0
		var b := {}
		for c in f.head.fine.cells:
			b[Vector3i(int(c[0]), int(c[1]), int(c[2]))] = true
		var changed := []
		for k in a:
			if not b.has(k):
				changed.append(k)
		for k in b:
			if not a.has(k):
				changed.append(k)
		t.check(not changed.is_empty(), "the %s nose is drawn (%d fine voxels other than the broad one's)" % [nm, changed.size()])
		var elsewhere := changed.filter(func(k): return absf(float(k.x) - 15.0) > 6.0 or float(k.z) < 22.0)
		t.check(elsewhere.is_empty(), "the %s nose: only the nose changes (%d voxels elsewhere)" % [nm, elsewhere.size()])
	w.queue_free()

## The man bald, each hairstyle of the arena's day his hair, sitting on his head (user: the base man
## completely bald, every hairstyle fitted to him, of that period): no style, no hair; each style its
## own cells round his scalp, out of his head and close on it; a style no longer offered drawn as the
## nearest; a receding man's temples bare; the hair piece's own blocks not drawn.
func test_bald_and_the_hairstyles_of_the_day() -> void:
	var w := _world()
	var count_hair := func(f: Fighter) -> int:
		var n := 0
		for c in f.head.fine.cells:
			if int(c[3]) == FineHead.HAIR:
				n += 1
		return n
	Physique.forced = "human"
	var bare := w.fighter(Vector3(0, 1.2, 0), 0.0, {}, {"skin": 0xc68e5e})
	Physique.forced = ""
	t.eq(count_hair.call(bare), 0, "no hairstyle: bald, no hair on him")
	var skin: Color = bare.head.fine.look.skin
	var crown_bare := true
	var own: PackedColorArray = bare.head.fine.own
	for s in (bare.head.fine.cells as Array).size():
		var c: Array = bare.head.fine.cells[s]
		if int(c[3]) == FineHead.SKIN and (int(c[4]) & FineHead.CAP) != 0 and absf(own[s].r - own[s].g) < 0.02:
			crown_bare = false   # (a hair's grey or brown, not his skin's warm tone)
	t.check(crown_bare, "his crown his skin")
	var x := 3.0
	var t0: Dictionary = FineHead.template()
	for st in FineHead.STYLES:
		Physique.forced = "human"
		var f := w.fighter(Vector3(x, 1.2, 0), 0.0, {"armor": [st]}, {"skin": 0xc68e5e})
		Physique.forced = ""
		x += 3.0
		var n: int = count_hair.call(f)
		t.check(n > 300, "%s drawn as his hair (%d cells)" % [st, n])
		t.eq(String(f.head.fine.look.style), st, "%s read as the style he wears" % st)
		# Close on his head: every cell of it over his scalp, a voxel of it or two out (but the
		# style's own locks off it: a fall, braids, a knot).
		var far := 0
		var c0: Vector3 = f.head.fine.wc
		for s in (f.head.fine.cells as Array).size():
			var c: Array = f.head.fine.cells[s]
			if int(c[3]) != FineHead.HAIR or (int(c[4]) & FineHead.HAIR_EXTRA) != 0:
				continue
			var v: Vector3 = (f.head.fine.xf[s] as Transform3D).origin - c0
			if v.length() > FineHead.outline(f.head, v.normalized()) + f.head.vf * f.head.part_scale * 1.2:
				far += 1
		t.check(far < n / 50, "%s close on his head (%d of %d off it)" % [st, far, n])
		# The piece's own blocks not drawn (his hair is the fine head's).
		for ad in f.head.get_meta("armor", []):
			if String(ad.id) == st and ad.node != null:
				var shown := 0
				for ci in (ad.cells as Array).size():
					if Physique.plate_xf(f.head, ad.cells[ci], ad.pts[ci] as Vector3, st).basis.get_scale().length() > 0.001:
						shown += 1
				t.eq(shown, 0, "%s: the piece's own blocks not drawn" % st)
	Physique.forced = "human"
	var old := w.fighter(Vector3(x, 1.2, 0), 0.0, {"armor": ["hair_mohawk"]}, {"skin": 0xc68e5e})
	var crop := w.fighter(Vector3(x + 3.0, 1.2, 0), 0.0, {"armor": ["hair_crop"]}, {"skin": 0xc68e5e})
	var rec := w.fighter(Vector3(x + 6.0, 1.2, 0), 0.0, {"armor": ["hair_crop"]}, {"skin": 0xc68e5e})
	Physique.forced = ""
	t.eq(String(old.head.fine.look.style), "hair_crop", "a mohawk (no longer offered) drawn as the Roman crop")
	rec.face_ids = ["hair_receding"]
	Physique.dress(rec, "human")
	t.check(count_hair.call(rec) < count_hair.call(crop), "a receding man's temples bare (%d of %d)" % [count_hair.call(rec), count_hair.call(crop)])
	# A bot: a style of the day by his name, the same each time; now and then none.
	var styles := {}
	for i in 24:
		var b := w.fighter(Vector3(0, 1.2, 6.0 + float(i) * 2.0), 0.0, {}, {"skin": 0xc68e5e})
		b.is_bot = true
		b.display_name = "Bot %d" % i
		Physique.dress(b, "human")
		styles[String(b.head.fine.look.style)] = true
	t.check(styles.size() >= 4 and (styles.has("hair_crop") or styles.has("hair_curls_top")), "the bots' hair of the day, by name (%s)" % ", ".join(styles.keys()))

## A smooth hairstyle can reveal the scalp between the corners of its
## locks. The buried scalp must follow the dye, even low behind the ears.
func test_hair_roots_cover_the_sides_and_nape_without_colouring_bare_skin() -> void:
	var w := _world()
	var skin := 0xe8b894
	var saved := Physique.forced
	Physique.forced = "human"
	var f := w.fighter(Vector3.UP, 0.0, {"armor": ["hair_topknot", "hc_dark", "helmet"]}, {"skin": skin})
	Physique.forced = saved
	var h: VoxelPart = f.head
	var look: Dictionary = h.fine.look.duplicate()
	var dye: Color = Physique.HAIR_DYES.hc_dark
	t.eq(look.hair, dye, "the hair colour carries under the helmet")
	var bare := look.duplicate()
	bare.style = ""
	for style in FineHead.STYLES:
		look.style = style
		var covered := 0
		var exposed := 0
		var errors := 0
		for c: Array in FineHead.template().cells:
			if int(c[3]) != FineHead.SKIN:
				continue
			var bits := int(c[4])
			if (bits & (FineHead.CAP | FineHead.SIDE)) or ((bits & FineHead.NAPE) and int(c[1]) >= 17):
				covered += 1
				if FineHead._color(c, look).r > dye.r:
					errors += 1
			elif bits == 0:
				exposed += 1
				if FineHead._color(c, look) != FineHead._color(c, bare):
					errors += 1
		t.check(covered > 500 and exposed > 50 and errors == 0, "%s covers its roots and keeps bare skin (%d errors)" % [style, errors])
	look.ids = ["hair_receding"]
	var bare_temples := 0
	for c: Array in FineHead.template().cells:
		if int(c[4]) & FineHead.CAP_RECEDE_OFF and FineHead._color(c, look) == FineHead._color(c, bare):
			bare_temples += 1
	t.check(bare_temples > 100, "receding hair leaves the temples bare")

## Under a helmet his hair stays on him, the helmet laid over it (user: tucked away, his bare scalp
## showed through the helmet, and would where a plate of it was knocked off): only what is tied up
## on his hair goes under it (the top of a fall, a topknot), what hangs below shows, and a knot
## comes out again as the plates over it are knocked off.
func test_hair_under_a_helmet() -> void:
	var w := _world()
	Physique.forced = "human"
	var f := w.fighter(Vector3(0, 1.2, 0), 0.0, {"armor": ["hair_long", "helmet"]}, {"skin": 0xc68e5e})
	var k := w.fighter(Vector3(2.0, 1.2, 0), 0.0, {"armor": ["hair_topknot", "helmet"]}, {"skin": 0xc68e5e})
	Physique.forced = ""
	var tucked: Dictionary = f.head.fine.get("tucked", {})
	var plain := 0
	var under := 0
	var extra_out := 0
	for s in (f.head.fine.cells as Array).size():
		var c: Array = f.head.fine.cells[s]
		if int(c[3]) != FineHead.HAIR:
			continue
		if tucked.has(s):
			under += 1
			if not FineHead.extra_hair(c):
				plain += 1
		elif FineHead.extra_hair(c):
			extra_out += 1
	t.eq(plain, 0, "none of the hair on his head is taken away under the helmet")
	t.check(under > 0, "the top of his fall goes under it (%d)" % under)
	t.check(extra_out > 0, "what hangs below it shows (%d)" % extra_out)
	var knot := func() -> int:
		var n := 0
		var tk: Dictionary = k.head.fine.get("tucked", {})
		for s in tk:
			if FineHead.extra_hair(k.head.fine.cells[s]):
				n += 1
		return n
	t.check(knot.call() > 0, "a topknot goes under the helmet (%d)" % knot.call())
	for ad in k.head.get_meta("armor", []):
		if String(ad.id) == "helmet":
			for ci in ad.on.size():
				if ad.on[ci] == 1:
					k._knock_plate(k.head, ad, ci, Vector3.UP, 1.0, false)
	t.eq(knot.call(), 0, "and comes out again as the helmet's plates are knocked off")

## A beard is the hair of his jaw, his chin and his lip, joined to him (user: some beards were not
## joined to the man at all: what hung below the chin was drawn as loose blocks under his head).
## Every beard of the game is its own cells on his face, each of them on his skin or on another of
## them that is, down to the end of a long beard, a fork or a braid; over the head's own voxels, so
## it goes with them; in his beard's colour; the piece's own blocks not drawn, not one; stubble no
## more than the colour of his jaw; and a bot's own beard his in the same way.
func test_every_beard_is_his_own_hair_joined_to_him() -> void:
	var w := _world()
	var beards := []
	for id in Data.armor.keys():
		if String(id).begins_with("beard_"):
			beards.append(String(id))
	beards.sort()
	t.check(beards.size() >= 10, "the game's beards (%d)" % beards.size())
	# The cells of his beard, and of his head and beard together, by where they are.
	var sort_cells := func(f: Fighter) -> Array:
		var beard := {}
		var all := {}
		var cells: Array = f.head.fine.cells
		for s in cells.size():
			var c: Array = cells[s]
			var k := Vector3i(int(c[0]), int(c[1]), int(c[2]))
			if int(c[3]) == FineHead.HAIR and (int(c[4]) & FineHead.BEARD) != 0:
				beard[k] = s
			elif int(c[3]) != FineHead.HAIR:
				all[k] = s
		return [beard, all]
	# How many of his beard's cells no chain of them touching one another leads back to his skin.
	var loose := func(beard: Dictionary, skin: Dictionary) -> int:
		var seen := {}
		var todo := []
		for k in beard:
			var on := false
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					for dz in [-1, 0, 1]:
						if skin.has(k + Vector3i(dx, dy, dz)):
							on = true
			if on:
				seen[k] = true
				todo.append(k)
		while not todo.is_empty():
			var k: Vector3i = todo.pop_back()
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					for dz in [-1, 0, 1]:
						var nb: Vector3i = k + Vector3i(dx, dy, dz)
						if beard.has(nb) and not seen.has(nb):
							seen[nb] = true
							todo.append(nb)
		return beard.size() - seen.size()
	var x := 0.0
	for id in beards:
		Physique.forced = "human"
		var f := w.fighter(Vector3(x, 1.2, 0), 0.0, {"armor": [id]}, {"skin": 0xc68e5e})
		Physique.forced = ""
		x += 3.0
		var h: VoxelPart = f.head
		if not t.check(not h.fine.is_empty(), "%s: a fine head" % id):
			continue
		var sorted: Array = sort_cells.call(f)
		var beard: Dictionary = sorted[0]
		# The piece's own blocks not drawn (they hung loose under his head).
		for ad in h.get_meta("armor", []):
			if String(ad.id) == id:
				var shown := 0
				for ci in (ad.cells as Array).size():
					if Physique.plate_xf(h, ad.cells[ci], ad.pts[ci] as Vector3, id).basis.get_scale().length() > 0.001:
						shown += 1
				t.eq(shown, 0, "%s: the piece's own blocks not drawn" % id)
		if id == "beard_stubble":
			t.eq(beard.size(), 0, "stubble: no more than the colour of his jaw")
			t.eq(int(h.fine.look.beard), 7, "stubble: his jaw painted")
			continue
		t.check(beard.size() > 20, "%s: the hair of his face (%d cells)" % [id, beard.size()])
		t.eq(String(h.fine.look.beard_id), id, "%s read as the beard he wears" % id)
		t.eq(loose.call(beard, sorted[1]), 0, "%s: every cell of it joined to him" % id)
		var off := 0
		var wrong := 0
		var bc: Color = h.fine.look.beard_c
		var sk: Color = h.fine.look.skin
		var low := 1000
		for k in beard:
			var s: int = beard[k]
			if int(h.fine.par[s]) < 0:
				off += 1
			var c: Color = h.fine.own[s]
			if absf(c.r - bc.r) + absf(c.g - bc.g) + absf(c.b - bc.b) > absf(c.r - sk.r) + absf(c.g - sk.g) + absf(c.b - sk.b):
				wrong += 1
			low = mini(low, k.y)
		t.eq(off, 0, "%s: each cell over one of the head's own voxels, and goes with it" % id)
		t.eq(wrong, 0, "%s: in his beard's colour" % id)
		if id in ["beard_philosopher", "beard_forked", "beard_braided"]:
			t.check(low <= -7, "%s hangs from his chin toward his chest (%d fine voxels below his head)" % [id, -low])
	# A bot's own beard (a full one, a goatee, a moustache by his name): the same hair on his face.
	var kinds := {}
	for i in 40:
		if kinds.size() >= 3:
			break
		Physique.forced = "human"
		var b := w.fighter(Vector3(x, 1.2, 0), 0.0, {}, {"skin": 0xc68e5e, "bot": true, "name": "Bot %d" % i, "slot": i})
		Physique.forced = ""
		x += 3.0
		var kind := int(b.head.fine.look.beard)
		if not FineHead.BOT_BEARDS.has(kind) or kinds.has(kind):
			continue
		kinds[kind] = true
		var sorted_b: Array = sort_cells.call(b)
		t.eq(String(b.head.fine.look.beard_id), String(FineHead.BOT_BEARDS[kind]), "a bot's beard (kind %d) his own hair" % kind)
		t.check((sorted_b[0] as Dictionary).size() > 20 and int(loose.call(sorted_b[0], sorted_b[1])) == 0, "and joined to him (%d cells)" % (sorted_b[0] as Dictionary).size())
	t.check(kinds.size() >= 2, "bots with beards of their own found (%d kinds)" % kinds.size())
	w.queue_free()

## An older save's hairstyle (its index into the list as it was) read as the same style, or the
## arena's nearest for one no longer offered, and saved so.
func test_an_old_saves_hairstyle() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	var keep = Save.get_value("look", {})
	for pair in [[6, "hair_crop"], [1, "hair_crop"], [5, "hair_long"], [7, "hair_curls_top"], [11, "hair_curls_top"], [9, "hair_bun"], [10, "hair_suebian"], [0, ""]]:
		Save.set_value("look", {"hair": pair[0], "skin": 1})
		var l: Dictionary = menu.look()
		t.eq(String(menu.LOOK_SLOTS.hair[l.hair]), String(pair[1]), "the old list's hairstyle %d read as %s" % pair)
		t.eq(int((Save.get_value("look", {}) as Dictionary).get("v", 1)), int(menu.LOOK_V), "and saved so")
		t.eq(int(menu.look().hair), int(l.hair), "the same when read again")
	Save.set_value("look", keep)
	menu.free()

## The plates one blow knocks off his helmet: his hair is laid again once, when the last of them has
## gone (Fighter._tuck_end), as it lies when it is laid again after each (a blast's ten plates each
## laid it anew, twenty milliseconds of the blast's frame).
func test_plates_knocked_off_in_one_blow_lay_his_hair_once() -> void:
	var w := _world()
	Physique.forced = "human"
	var k := w.fighter(Vector3(0, 1.2, 0), 0.0, {"armor": ["hair_topknot", "helmet"]}, {"skin": 0xc68e5e})
	var each := w.fighter(Vector3(2.0, 1.2, 0), 0.0, {"armor": ["hair_topknot", "helmet"]}, {"skin": 0xc68e5e})
	Physique.forced = ""
	var helmet := func(f: Fighter) -> Dictionary:
		for ad in f.head.get_meta("armor", []):
			if String(ad.id) == "helmet":
				return ad
		return {}
	var tucked := func(f: Fighter) -> Array:
		var keys: Array = (f.head.fine.get("tucked", {}) as Dictionary).keys()
		keys.sort()
		return keys
	var before: int = (tucked.call(k) as Array).size()
	# A blast over the top of his head, behind: the plates turned to it go, the rest hold.
	var res := {}
	k._blast_plates(k.head, Vector3(0, k.head.half_ext.y + 0.12, -k.head.half_ext.z - 0.1), 40.0, 3.0, 0.0, res)
	var ha: Dictionary = helmet.call(k)
	var hb: Dictionary = helmet.call(each)
	var gone := int(res.get("armor_hit", 0))
	t.check(gone >= 2 and int(ha.alive) > 0, "the blast takes plates off his helmet (%d, %d left)" % [gone, int(ha.alive)])
	t.check(k._tuck_hold == 0 and not k._tuck_due, "his hair is laid when the last of them has gone")
	# The same plates off the other man one by one, his hair laid after each.
	for ci in ha.on.size():
		if ha.on[ci] == 0 and hb.on[ci] == 1:
			each._knock_plate(each.head, hb, ci, Vector3.UP, 1.0, false)
	t.check(tucked.call(k) == tucked.call(each), "as it lies laid after each plate (%d under the helmet still, %d before)" % [(tucked.call(k) as Array).size(), before])
	t.check((tucked.call(k) as Array).size() < before, "what the plates held under it is out")
