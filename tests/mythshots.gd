extends Node
## The myth pack on show (`-- --probe mythshots`, needs a display): a man with limbs of stone, a statue and what happens to it, the stares' tells,
## Medusa and her victims, Talos' nail, the Nemean Lion, the Phoenix and its ashes, the griffin's gust, the Cyclops' eye, the physician's table
## with a limb of stone on it; each as a picture saved in SHOT_DIR (SCENES: a comma list of which, all when empty). Prints what it saw.

var out := ""
var m: Match
var cam: Camera3D

const WAIT_SCALE := 4.0
const SCENES := ["looks", "stone_limbs", "statue", "stone_break", "statue_shatter", "gaze_basilisk", "medusa", "medusa_release", "talos", "nemean", "phoenix_look", "phoenix_air", "phoenix_gust", "phoenix_wounds", "phoenix", "griffin_gust", "cyclops_eye", "physician_stone", "campaign_days", "talos_wound", "medusa_face", "gaze_probe", "talos_hit"]

func _ready() -> void:
	# (A software renderer takes seconds a frame: the fights are waited through at four steps of the physics a frame, and shown at one: _snap.)
	Engine.time_scale = WAIT_SCALE
	out = OS.get_environment("SHOT_DIR")
	if out == "":
		out = "/tmp"
	var want := OS.get_environment("SCENES").split(",", false)
	for sc in SCENES:
		if not want.is_empty() and not want.has(sc):
			continue
		await call("_scene_" + sc)
	get_tree().quit()

func _world() -> void:
	m = Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "decrees": [], "hazards": []})
	m.set_process(false)
	cam = m.cam
	m.me.f.teleport(Vector3(0, 0, 17))   # (the foes that look for him face this way: the camera's, which stands in front of him)

func _man(at: Vector3, yaw := 0.0, main := "gladius"):
	var e = m.spawn_fighter({"kind": "npc", "name": "Gladiator", "loadout": {"main": main, "off": ""}, "team": Match.ENEMY_TEAM, "pos": at, "yaw": yaw})
	e.drive = func(_e): return {}
	return e

## A foe of the campaign's data as it comes in it, held still where it is (a dummy).
func _foe(key: String, at: Vector3, yaw := 0.0):
	var spec: Dictionary = m.enemy_spec({"e": key, "boss": true}, 0, 1)
	spec.pos = at
	spec.yaw = yaw
	var e = m.spawn_fighter(spec)
	e.training = "still"
	return e

func _beast(key: String, at: Vector3, yaw := 0.0, scale = null):
	var spec := {"beast": key, "team": Match.ENEMY_TEAM, "pos": at, "yaw": yaw}
	if scale != null:
		spec["scale"] = scale
	var e = m.spawn_beast(spec)
	e.training = "still"
	var b = e.f
	b.sp = b.sp.duplicate()
	b.sp.speed = 0.0
	b.sp.lunge = 0.0
	b.sp.flies = false
	b.sp.breath = null
	return e

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _until(cond: Callable, max_steps: int) -> bool:
	for i in max_steps:
		if cond.call():
			return true
		await get_tree().physics_frame
	return false

func _phase(e) -> String:
	return String(m.gaze.states.get(e.id, {}).get("phase", "?"))

func _shoot(name: String, target: Vector3, from: Vector3, fov := 40.0) -> void:
	cam.fov = fov
	cam.global_position = from
	cam.look_at(target, Vector3.UP)
	await _snap(name)

## The screen as it is now, saved.
func _snap(name: String) -> void:
	Engine.time_scale = 1.0
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	Engine.time_scale = WAIT_SCALE
	print("saved ", name)

func _end() -> void:
	m.queue_free()
	await get_tree().process_frame

func _blow(f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3, J: float, type := "blunt") -> Dictionary:
	return f.apply_hit(part, {"impulse": J, "type": type, "hardness": 0.9, "sharpness": 0.9 if type != "blunt" else 0.0, "point": at, "dir": dir.normalized(), "axis": Vector3.RIGHT, "edge": Vector3.RIGHT, "heavy": 0.9, "thrust": 1.0 if type == "point" else 0.0, "tpower": 1.0})

## A blow as the fight deals one: the part struck, and the match told of it (its blood, its sparks, its sounds), as Combat tells it.
func _hit(f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3, J: float, type := "edge") -> Dictionary:
	var res := _blow(f, part, at, dir, J, type)
	m._on_hit({"kind": "hit", "p": at, "dir": dir.normalized(), "J": J, "type": type, "char": f, "part": part, "attacker": m.me.f, "res": res, "killed": false})
	return res

## The three new men of myth, in the new look, close and in company.
func _scene_looks() -> void:
	_world()
	var ta = _foe("talos", Vector3(0, 0.02, 3.0), 0.0)
	var me_ = _man(Vector3(2.6, 0.02, 3.0), 0.0)
	var med = _foe("medusa", Vector3(-2.6, 0.02, 3.0), 0.0)
	await _steps(120)
	await _shoot("looks_three", Vector3(0, 1.4, 3.0), Vector3(0.4, 1.9, 13.0), 40.0)
	var th: Vector3 = ta.f.head.global_position
	await _shoot("talos_portrait", th, th + Vector3(0.2, 0.2, 4.2), 30.0)
	var mh: Vector3 = med.f.head.global_position
	await _shoot("medusa_portrait_new", mh, mh + Vector3(0.2, 0.1, 1.5), 28.0)
	await _shoot("medusa_threequarter", mh + Vector3(0, 0.05, 0), mh + Vector3(0.95, 0.25, 1.15), 30.0)
	await _shoot("medusa_game_distance", med.f.torso.global_position + Vector3(0, 0.2, 0), med.f.torso.global_position + Vector3(0.6, 0.45, 4.2), 36.0)
	await _end()

# ---------- Stone ----------

func _scene_stone_limbs() -> void:
	_world()
	var a = _man(Vector3(-1.1, 0.02, 2.0), 0.0)
	var b = _man(Vector3(1.1, 0.02, 2.0), 0.0, "warhammer")
	await _steps(90)
	var f: Fighter = a.f
	Stone.petrify(f, "armL", 99, f.by_name.forearmL.global_position)
	Stone.petrify(f, "legR", 99, f.by_name.shinR.global_position)
	await _steps(50)
	var c: Vector3 = f.torso.global_position
	await _shoot("stone_limbs_front", c + Vector3(0, 0.05, 0), c + Vector3(0.9, 0.35, 2.4), 38.0)
	# Half way: the stone creeping over an arm.
	Stone.release_all(b.f, true)
	Stone.petrify(b.f, "armR", -1, b.f.by_name.forearmR.global_position)
	await _steps(6)
	var c2: Vector3 = b.f.torso.global_position
	await _shoot("stone_creeping", c2 + Vector3(0, 0.05, 0), c2 + Vector3(-0.9, 0.3, 2.3), 38.0)
	await _end()

func _scene_statue() -> void:
	_world()
	var a = _man(Vector3(-1.2, 0.02, 2.0), 0.4)
	var b = _man(Vector3(1.2, 0.02, 2.0), -0.4, "warhammer")
	await _steps(90)
	Stone.petrify(a.f, "torso", 99, a.f.head.global_position)
	await _steps(70)
	var mid: Vector3 = (a.f.torso.global_position + b.f.torso.global_position) * 0.5
	await _shoot("statue_and_man", mid + Vector3(0, 0.1, 0), mid + Vector3(0.4, 0.55, 5.4), 38.0)
	var c: Vector3 = a.f.torso.global_position
	await _shoot("statue_close", c + Vector3(0, 0.1, 0), c + Vector3(1.2, 0.4, 2.6), 36.0)
	await _end()

## A blow snaps a limb of stone off, bloodless, and what is left of it crumbles on the sand.
func _scene_stone_break() -> void:
	_world()
	var a = _man(Vector3(-0.6, 0.02, 2.0), 0.0)
	await _steps(90)
	var f: Fighter = a.f
	Stone.petrify(f, "armL", 99, f.by_name.forearmL.global_position)
	await _steps(60)
	var fore: VoxelPart = f.by_name.forearmL
	var c: Vector3 = f.torso.global_position
	_blow(f, fore, fore.global_position, Vector3(-1.0, -0.2, -0.3), 120.0)
	await _steps(5)
	await _shoot("stone_snap", c, c + Vector3(0.9, 0.5, 2.6), 40.0)
	await _steps(30)
	await _shoot("stone_rubble", c + Vector3(-0.2, -0.3, 0), c + Vector3(0.9, 0.9, 2.6), 40.0)
	await _end()

## A statue is struck: it goes to pieces, and is a heap of rubble.
func _scene_statue_shatter() -> void:
	_world()
	var a = _man(Vector3(0, 0.02, 2.0), 0.3)
	await _steps(90)
	Stone.petrify(a.f, "torso", 99, a.f.head.global_position)
	await _steps(70)
	var c: Vector3 = a.f.torso.global_position
	await _shoot("statue_before_blow", c + Vector3(0, 0.1, 0), c + Vector3(1.3, 0.45, 3.0), 38.0)
	_blow(a.f, a.f.torso, c, Vector3(-0.5, -0.1, -1.0), 190.0)
	await _steps(6)
	await _shoot("statue_shattering", c, c + Vector3(1.3, 0.55, 3.0), 42.0)
	await _steps(100)
	await _shoot("statue_rubble", c + Vector3(0, -0.4, 0), c + Vector3(1.4, 1.0, 3.2), 42.0)
	await _end()

# ---------- The stares ----------

## The Basilisk lays its line (the tell), and the limb it fell on is stone.
func _scene_gaze_basilisk() -> void:
	_world()
	var e = _beast("basilisk", Vector3(0, 0.1, 5.5), PI)
	m.me.f.teleport(Vector3(0, 0, 0))
	await _steps(5)
	m.gaze.states[e.id].t = 0.0
	if await _until(func(): return _phase(e) == "wind", 300):
		await _steps(60)
		await _shoot("gaze_basilisk_tell", Vector3(0, 0.2, 2.6), Vector3(4.6, 3.4, 0.4), 52.0)
	await _until(func(): return _phase(e) == "rest", 300)
	await _steps(60)
	var c: Vector3 = m.me.f.torso.global_position
	await _shoot("gaze_basilisk_result", c, c + Vector3(1.0, 0.5, 2.6), 40.0)
	await _end()

## Medusa: her face, her stare held on a man, and what it makes of him.
func _scene_medusa() -> void:
	_world()
	var e = _foe("medusa", Vector3(0, 0.02, 5.2), PI)
	m.me.f.teleport(Vector3(0, 0, 0))
	await _steps(5)
	m.gaze.states[e.id].t = 0.0
	if await _until(func(): return _phase(e) == "wind", 300):
		await _steps(80)
		await _shoot("gaze_medusa_tell", Vector3(0, 0.3, 2.6), Vector3(4.8, 3.6, 0.2), 52.0)
	await _until(func(): return _phase(e) == "hold", 300)
	await _steps(150)
	var c: Vector3 = m.me.f.torso.global_position
	await _shoot("gaze_medusa_holding", c + Vector3(0, 0.1, 1.2), c + Vector3(2.3, 1.4, 1.2), 48.0)
	await _until(func(): return m.me.f.petrified or _phase(e) == "rest", 600)
	await _steps(30)
	await _shoot("medusa_victim", c, c + Vector3(1.0, 0.45, 2.6), 40.0)
	await _end()

## Medusa's face in the sun (the sun is behind the camera: she stands where the stands face it, her face to the camera): close, three quarters, and as the fight sees her.
func _scene_medusa_face() -> void:
	_world()
	var e = _foe("medusa", Vector3(0, 0.02, -3.0), 0.0)
	await _steps(30)
	var hd: Vector3 = e.f.head.global_position
	var hb: Basis = e.f.head.global_transform.basis
	var fwd: Vector3 = (hb * Vector3(0, 0, 1)).normalized()
	var right: Vector3 = (hb * Vector3(1, 0, 0)).normalized()
	await _shoot("medusa_face", hd, hd + fwd * 1.3 + Vector3(0, 0.08, 0), 26.0)
	await _shoot("medusa_three_quarters", hd, hd + fwd * 1.5 + right * 0.9 + Vector3(0, 0.2, 0), 28.0)
	await _shoot("medusa_in_the_arena", e.f.torso.global_position + Vector3(0, 0.1, 0), Vector3(2.2, 1.7, 3.6), 40.0)
	await _end()

## She dies, and what she turned to stone is flesh again (the party kept stone by her, then free).
func _scene_medusa_release() -> void:
	_world()
	var e = _foe("medusa", Vector3(1.2, 0.02, 5.0), PI)
	var f: Fighter = m.me.f
	f.teleport(Vector3(-0.6, 0, 1.0))
	var b = _man(Vector3(0.9, 0.02, 1.0), 0.0)
	await _steps(60)
	Stone.petrify(f, "torso", e.id, f.head.global_position, true)
	Stone.petrify(b.f, "armR", e.id, b.f.by_name.forearmR.global_position)
	Stone.petrify(b.f, "legL", e.id, b.f.by_name.shinL.global_position)
	await _steps(80)
	var mid := Vector3(0.1, 1.0, 1.0)
	await _shoot("medusa_victims_stone", mid, mid + Vector3(0.4, 0.4, 4.6), 42.0)
	e.f.die("test")
	await _steps(70)
	await _shoot("medusa_dead_victims_free", mid, mid + Vector3(0.4, 0.4, 4.6), 42.0)
	await _end()

# ---------- Foes ----------

## Talos beside a man; the gold nail in his heel from behind; the nail out and what it held.
func _scene_talos() -> void:
	_world()
	var e = _foe("talos", Vector3(0, 0.02, 3.0), 0.0)
	var small = _man(Vector3(2.4, 0.02, 3.0), 0.0)
	await _steps(90)
	var f: Fighter = e.f
	await _shoot("talos_and_man", f.torso.global_position + Vector3(0.5, -0.2, 0), Vector3(1.5, 1.9, 12.5), 42.0)
	var shin: VoxelPart = f.by_name.shinR
	var nail := MonsterLook.plug_cells(shin)
	var c := Vector3.ZERO
	for i in nail:
		c += shin.local_of(i)
	c = shin.to_global(c / float(nail.size()))
	var back: Vector3 = -(shin.global_transform.basis * Vector3(0, 0, 1)).normalized()
	await _shoot("talos_heel", c + Vector3(0, 0.15, 0), c + back * 1.0 + Vector3(1.1, 0.3, 0), 34.0)
	await _shoot("talos_heel_other_side", c + Vector3(0, 0.15, 0), c + back * 1.0 + Vector3(-1.1, 0.3, 0), 34.0)
	_blow(f, shin, c, -back + Vector3(0, 0.1, 0), 90.0, "edge")
	await _steps(14)
	await _shoot("talos_nail_out", c + Vector3(0, 0.1, 0), c + back * 1.0 + Vector3(1.1, 0.3, 0), 34.0)
	await _end()

## The nail pulled from the lit side of the heel: the blow, and what the heel shows a moment and some seconds after.
func _scene_talos_wound() -> void:
	_world()
	var e = _foe("talos", Vector3(0, 0.02, 3.0), 0.0)
	await _steps(90)
	var f: Fighter = e.f
	var shin: VoxelPart = f.by_name.shinR
	var nail := MonsterLook.plug_cells(shin)
	var c := Vector3.ZERO
	for i in nail:
		c += shin.local_of(i)
	c = shin.to_global(c / float(nail.size()))
	var back: Vector3 = -(shin.global_transform.basis * Vector3(0, 0, 1)).normalized()
	_hit(f, shin, c, -back + Vector3(0, 0.1, 0), 90.0, "edge")
	await _steps(5)
	await _shoot("talos_nail_sparks", c + Vector3(0, 0.15, 0), c + back * 1.0 + Vector3(-1.1, 0.3, 0), 34.0)
	await _steps(20)
	await _shoot("talos_nail_out_lit", c + Vector3(0, 0.15, 0), c + back * 1.0 + Vector3(-1.1, 0.3, 0), 34.0)
	await _end()

## A blow on Talos' flank from the camera's side (his club is in front of his chest): it rings off the bronze in sparks, and where it cuts, molten gold flies, not blood.
func _scene_talos_hit() -> void:
	_world()
	var e = _foe("talos", Vector3(0, 0.02, 3.0), 0.0)
	await _steps(90)
	var f: Fighter = e.f
	var c: Vector3 = f.torso.global_position + Vector3(0, 0.25, 0)
	var side := Vector3(-1, 0, 0)
	var at := _surface(c + side * 6.0, c)
	_hit(f, f.torso, at, -side + Vector3(0, -0.1, 0), 110.0, "edge")
	await _steps(4)
	await _shoot("talos_bronze_hit", at, at + side * 3.0 + Vector3(0, 0.5, 1.8), 38.0)
	await _end()

## Where a ray from `from` toward `to` first meets a body (the men's and the beasts' layer), or `to` where it meets none.
func _surface(from: Vector3, to: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(from, to, VoxelPart.LAYER_BODY)
	var r := m.get_world_3d().direct_space_state.intersect_ray(q)
	return r.position if not r.is_empty() else to

## A blade across the flank nearest the camera (it comes from the camera's side, so the sparks or the blood fly out at the camera), shot a moment after.
func _flank_blow(name: String, f: Fighter, J := 70.0) -> void:
	var c: Vector3 = f.torso.global_position + Vector3(0, 0.25, 0)
	var side := Vector3(-1, 0, 0)
	var at := _surface(c + side * 3.0, c)
	_hit(f, f.torso, at, -side + Vector3(0, -0.1, 0), J, "edge")
	await _steps(4)
	await _shoot(name, at, at + side * 2.4 + Vector3(0, 0.45, 1.1), 34.0)

## A blow on the Phoenix: embers and a lick of fire out of the wound, and no blood (a lion's, for the comparison, is the Nemean scene's).
func _scene_phoenix_wounds() -> void:
	_world()
	var e = _beast("phoenix", Vector3(0, 0.1, 5.0), 0.0)
	await _steps(90)
	await _flank_blow("phoenix_wound_small", e.f, 45.0)
	await _steps(40)
	await _flank_blow("phoenix_wound_deep", e.f, 120.0)
	await _end()

## The Nemean Lion beside an ordinary one.
func _scene_nemean() -> void:
	_world()
	var lion = _beast("lion", Vector3(-2.4, 0.1, 5.0), 0.0)
	var nem = _beast("nemean", Vector3(2.4, 0.1, 5.0), 0.0)
	await _steps(90)
	var mid := Vector3(0, 1.0, 5.0)
	await _shoot("nemean_and_lion", mid, mid + Vector3(0, 0.6, 9.5), 44.0)
	var c: Vector3 = nem.f.torso.global_position
	await _shoot("nemean_close", c + Vector3(0, 0.3, 0), c + Vector3(-1.6, 0.9, 5.6), 40.0)
	# A blade on its flank: the hide turns it (sparks, glints, a ring); and on an ordinary lion the same blow draws blood.
	await _flank_blow("nemean_hide_sparks", nem.f)
	await _flank_blow("lion_blood_for_comparison", lion.f)
	await _end()

## The Phoenix as a bird of fire, from the front, the side, behind (the tail) and close (the head).
func _scene_phoenix_look() -> void:
	_world()
	var e = _beast("phoenix", Vector3(0, 0.1, 5.0), 0.0)
	await _steps(90)
	var c: Vector3 = e.f.torso.global_position
	await _shoot("phoenix_three_quarters", c + Vector3(0, 0.5, 0), c + Vector3(-5.2, 1.0, 8.0), 42.0)
	await _shoot("phoenix_side", c + Vector3(0, 0.5, -0.6), c + Vector3(-9.5, 0.8, -0.6), 44.0)
	await _shoot("phoenix_back_tail", c + Vector3(0, 0.0, -1.0), c + Vector3(2.5, 2.2, -8.0), 46.0)
	var h: Vector3 = e.f.head.global_position
	await _shoot("phoenix_head_close", h + Vector3(0, 0.1, 0.0), h + Vector3(-1.6, 0.5, 3.4), 34.0)
	var wp: Vector3 = e.f.by_name.wingL.global_position
	await _shoot("phoenix_wing_close", wp, wp + Vector3(-4.2, 0.4, 3.8), 40.0)
	await _end()

## The Phoenix in the air (its wings beating, its legs hanging under it): it is let hunt the man and fly when it will.
func _scene_phoenix_air() -> void:
	_world()
	var e = m.spawn_beast({"beast": "phoenix", "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 7.0), "yaw": PI})
	var b: Beast = e.f
	m.me.f.teleport(Vector3(0, 0, 0.6))
	b.ai["fly_cool"] = 0.0
	await _steps(30)
	if await _until(func(): return b.flying, 1800):
		await _steps(50)
		var c: Vector3 = b.torso.global_position
		await _shoot("phoenix_in_flight", c, c + Vector3(-8.5, 0.5, 2.5), 52.0)
		await _steps(13)
		c = b.torso.global_position
		await _shoot("phoenix_in_flight_beat", c, c + Vector3(-8.5, 0.5, 2.5), 52.0)
		await _steps(40)
		c = b.torso.global_position
		await _shoot("phoenix_in_flight_front", c, c + Vector3(1.5, 0.0, 9.0), 52.0)
	else:
		print("the Phoenix did not take to the air")
	await _end()

## The Phoenix's wings go up and beat a gust of embers over the sand and the man in it.
func _scene_phoenix_gust() -> void:
	_world()
	var e = _beast("phoenix", Vector3(0, 0.1, 5.6), PI)
	m.me.f.teleport(Vector3(0, 0, 0.6))
	await _steps(5)
	m.gaze.states[e.id].t = 0.0
	if await _until(func(): return _phase(e) == "wind", 300):
		await _steps(90)
		await _shoot("phoenix_gust_tell", Vector3(0, 1.0, 3.2), Vector3(7.0, 3.6, 1.6), 56.0)
	await _until(func(): return float(m.gaze.states[e.id].t) > 0.0 and _phase(e) == "rest", 300)
	await _steps(14)
	await _shoot("phoenix_gust_falls", Vector3(0, 1.0, 3.0), Vector3(7.0, 2.8, 1.8), 56.0)
	await _end()

## The Phoenix; its ashes; its rising from them.
func _scene_phoenix() -> void:
	_world()
	var e = _beast("phoenix", Vector3(0, 0.1, 5.0), 0.0)
	await _steps(90)
	var c: Vector3 = e.f.torso.global_position
	await _shoot("phoenix_portrait", c + Vector3(0, 0.3, 0), c + Vector3(-1.8, 1.0, 6.2), 42.0)
	e.f.die("test")
	await _steps(int(Ashes.CRUMBLE_T * 60.0) + 12)
	var p: Vector3 = m.ashes.heaps[0].p if not m.ashes.heaps.is_empty() else c
	await _shoot("phoenix_crumbles_in_flame", p + Vector3(0, 0.3, 0), p + Vector3(-1.8, 1.5, 4.2), 40.0)
	await _steps(120)
	await _shoot("phoenix_ashes", p + Vector3(0, 0.2, 0), p + Vector3(-1.6, 1.4, 3.6), 40.0)
	await _until(func(): return not m.ashes.heaps.is_empty() and float(m.ashes.heaps[0].t) >= Ashes.WAIT - 0.8, 1200)
	await _shoot("phoenix_ashes_about_to_rise", p + Vector3(0, 0.2, 0), p + Vector3(-1.6, 1.4, 3.6), 40.0)
	await _until(func(): return m.entities.any(func(x): return x.get("reborn", false)), 1200)
	await _steps(14)
	await _shoot("phoenix_rises", p + Vector3(0, 0.8, 0), p + Vector3(-2.2, 1.6, 5.0), 42.0)
	await _end()

## The griffin's wings go up and lay a cone on the sand; the gust falls and drives a man back.
func _scene_griffin_gust() -> void:
	_world()
	var e = _beast("griffin", Vector3(0, 0.1, 5.6), PI)
	m.me.f.teleport(Vector3(0, 0, 0.6))
	await _steps(5)
	m.gaze.states[e.id].t = 0.0
	if await _until(func(): return _phase(e) == "wind", 300):
		await _steps(90)
		await _shoot("gust_tell", Vector3(0, 0.6, 2.8), Vector3(5.6, 3.6, 1.2), 56.0)
	await _until(func(): return float(m.gaze.states[e.id].t) > 0.0 and _phase(e) == "rest", 300)
	await _steps(14)
	await _shoot("gust_falls", Vector3(0, 0.8, 2.6), Vector3(5.6, 2.6, 1.4), 56.0)
	await _steps(40)
	var c: Vector3 = m.me.f.torso.global_position
	await _shoot("gust_man_driven_back", c, c + Vector3(3.4, 1.6, 1.2), 46.0)
	await _end()

## The Cyclops, and a point driven into his eye.
func _scene_cyclops_eye() -> void:
	_world()
	var e = _foe("cyclops", Vector3(0, 0.02, 4.0), 0.0)
	await _steps(90)
	var f: Fighter = e.f
	var hd: Vector3 = f.head.global_position
	await _shoot("cyclops_eye_before", hd, hd + Vector3(0.3, 0.1, 3.0), 30.0)
	var at: Vector3 = hd
	for i in f._eye_cells():
		if f.head.fx[i] == 4 and f.head.fy[i] == 6:
			at = f.head.to_global(f.head.local_of(i))
	var into: Vector3 = -(f.head.global_transform.basis * Vector3(0, 0, 1)).normalized()
	_blow(f, f.head, at, into, 220.0, "point")
	await _steps(10)
	var h2: Vector3 = f.head.global_position   # (he reels: the head is not where it was)
	print("cyclops after the stab: head ", h2, " (was ", hd, ") severed ", f.head.severed, " state ", f.state, " torso ", f.torso.global_position, " enraged ", f.enraged)
	await _shoot("cyclops_eye_stabbed", h2, h2 + Vector3(0.3, 0.1, 3.4), 32.0)
	print("cam ", cam.global_position, " looks ", -cam.global_transform.basis.z)
	await _steps(40)
	await _shoot("cyclops_blind_rage", f.torso.global_position + Vector3(0, 0.4, 0), Vector3(2.0, 2.0, 11.0), 44.0)
	await _end()

# ---------- The physician ----------

## The physician's table, a limb of stone on it (a Basilisk's gaze left it): the offer to wake it.
func _scene_physician_stone() -> void:
	Save.set_value("coins", 1000)
	Save.set_value("stage", 6)
	var b := Body.empty()
	b.stone = {"armL": 1, "shinR": 1}
	b.fractures = {"forearmR": 2}
	Save.set_value("body", Body.sanitize(b))
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	var fake := Match.new()
	fake.mode = "yard"
	add_child(fake)
	menu.match_ = fake
	menu.show_screen("physician")
	for i in 90:
		await get_tree().process_frame
	await _snap("physician_stone")
	menu.match_ = null
	fake.queue_free()
	menu.queue_free()
	await get_tree().process_frame

## The four boss days of the campaign as a player meets them (the menu starts the bout as the gate does: the stage's gear, the foe in at his gate): the
## game's own screen, the HUD on it. DAYS: a comma list of the bouts (28 Talos, 36 the Nemean Lion, 44 the Phoenix, 48 Medusa), all when empty.
func _scene_campaign_days() -> void:
	var want := OS.get_environment("DAYS").split(",", false)
	var names := {28: "talos", 36: "nemean", 44: "phoenix", 48: "medusa"}
	for n in [28, 36, 44, 48]:
		if not want.is_empty() and not want.has(str(n)):
			continue
		var menu = load("res://scripts/ui/menu.gd").new()
		menu.backdrop_off = true
		add_child(menu)
		await get_tree().process_frame
		menu.start({"mode": "campaign", "stage": n, "bout": n, "loadout": {"main": "gladius", "off": "roundShield"}})
		await _steps(40)
		await _snap("campaign_%d_%s_gate" % [n, names[n]])
		if OS.get_environment("GATE_ONLY") == "":   # (the arena after it costs minutes a day in a software renderer)
			await _steps(220)
			await _snap("campaign_%d_%s" % [n, names[n]])
		menu._end_match()
		await get_tree().process_frame
		menu.queue_free()
		await get_tree().process_frame

## (Timing: what a frame costs while a stare is on, with its drawing on or off: GAZEFX=0.)
func _scene_gaze_probe() -> void:
	_world()
	var e = _foe("medusa", Vector3(0, 0.02, 5.2), PI)
	m.me.f.teleport(Vector3(0, 0, 0))
	await _steps(5)
	if OS.get_environment("GAZEFX") == "0":
		m.gaze_fx.set_process(false)
	m.gaze.states[e.id].t = 0.0
	var t0 := Time.get_ticks_msec()
	for i in 40:
		await get_tree().physics_frame
		print("PROBE frame ", i, " phase ", _phase(e), " ", Time.get_ticks_msec() - t0, " ms")
		t0 = Time.get_ticks_msec()
	await _end()

