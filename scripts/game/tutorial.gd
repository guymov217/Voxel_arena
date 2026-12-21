class_name Tutorial
extends RefCounted
## The tutorial: every key of the fight in a short step of its own, each done the moment the
## player has done it once (no walls of text; the few pages to read turn by themselves), a dummy
## to practise on, then a real recruit to beat. After him the menu takes the player on to the
## forge's own lesson (ForgeLesson). The keys in the texts are the player's own bindings. It
## measures what the player did from his fighter and his input; Match plays it in training mode
## and the HUD shows the step.

## A step: its title, what to do in it with the player's keys (`keys`, bindings) and mouse buttons
## (`mouse`: "main" swings the sword, "off" the shield; left-handed, the other way round) put into
## its text in that order, and for a page to read, how long it stays up (s).
const STEPS := [
	{"id": "move", "title": "Walk", "text": "%s %s %s %s to walk, hold %s to run. Take a few steps.", "keys": ["forward", "left", "back", "right", "sprint"]},
	{"id": "look", "title": "Look", "text": "Move the mouse with no button held to look around. Look all the way round."},
	{"id": "jump", "title": "Jump and crouch", "text": "%s jumps (and struggles free when someone holds you); hold %s to crouch. Do both.", "keys": ["jump", "crouch"]},
	{"id": "freelook", "title": "Look round you", "text": "Hold the middle button and move the mouse: the view goes round you while you stand still. Let go and it swings back."},
	{"id": "swing", "title": "Swing", "text": "Hold the %s button and sweep the mouse: the sword follows your hand. Hit the dummy twice. Fast sweeps cut deep.", "mouse": ["main"]},
	{"id": "twist", "title": "Turn the blade", "text": "Roll the wheel: the sword turns in your hand, so the edge leads the cut and not the flat. Roll it a few notches."},
	{"id": "thrust", "title": "Thrust", "text": "Press %s: the blade is laid on the crosshair and driven straight out, your weight behind it, and comes back. Hold %s and the point stays out. Aim with the mouse: the stab goes where you look.", "keys": ["thrust", "thrust"]},
	{"id": "guard", "title": "Guard", "text": "Hold the %s button: now the mouse moves the shield. Raise it up for a moment.", "mouse": ["off"]},
	{"id": "kick", "title": "Kick and shove", "text": "%s kicks (and stamps on a man who is down), %s shoves. Hold %s for a hard kick to the belly: it wounds and throws a man back. Kick or shove the dummy.", "keys": ["kick", "shove", "kick"]},
	{"id": "swap", "title": "Swap hands", "text": "%s swaps what your hands hold: the sword to the left, the shield to the right. Swap, then swap back.", "keys": ["swap"]},
	{"id": "throw", "title": "Throw", "text": "Hold %s to aim, let go to throw: the right hand first, then the left. Throw the sword, then the shield, at the dummy.", "keys": ["throw"]},
	{"id": "fists", "title": "Fists", "text": "With empty hands you box: the fists come up in a guard. Hold a button and sweep, as with the sword: punch the dummy twice."},
	{"id": "grab", "title": "Grab", "text": "By the dummy, hold a mouse button and press %s: that hand takes hold of him (both buttons, both hands). %s throws him, %s again lets go. Take hold of him.", "keys": ["grab", "throw", "grab"]},
	{"id": "pickup", "title": "Pick up", "text": "A longsword lies by you: walk over and press %s to pick it up.", "keys": ["grab"]},
	{"id": "both", "title": "Both hands", "text": "%s puts both hands on the hilt: slower to start, much more behind each blow; again, and one hand lets go. Take it in both hands.", "keys": ["grip"]},
	{"id": "items", "title": "Your kit", "text": "The number keys take up what is in your kit, the slots at the bottom: press 1 for the smoke pot, then %s throws it at the dummy. The market sells pots for the campaign.", "keys": ["throw"]},
	{"id": "crowd", "title": "The crowd", "text": "%s taunts the crowd, %s strikes a pose: the crowd loves a show. Do one.", "keys": ["taunt", "emote"]},
	{"id": "keys", "title": "More keys", "read": 12.0, "text": "Hold %s to play dead. In co-op, hold %s beside a fallen teammate to help them up. Hold %s to talk in a room. %s restarts the round. Press Esc to pause. Change keys in Settings.", "keys": ["limp", "revive", "talk", "restart"]},
	{"id": "body", "title": "Blood and breath", "read": 10.0, "text": "Two bars: your blood (wounds bleed until they close; a cut artery spurts) and your breath (every hard stroke costs some; out of breath you are slower and weaker). The figure shows every wound and every piece you have lost."},
	{"id": "yard", "title": "The yard", "read": 10.0, "text": "Between bouts the yard has the smith (weapons and armour, both mended there as they wear), the market (pots, the Hand of Jupiter: twice a bout, it holds a man where you look, the wheel draws him in, F hurls him), the physician for your wounds, and the trainer: strength, blow, wind, hide, blood and footing, a session at a time, no further than the bouts you have won."},
	{"id": "fight", "title": "A real fight", "text": "A recruit steps in, and he fights back. Beat him. (You cannot die in here.)"},
]
const POT := "smoke"   # the kit's step: a pot that blinds, and hurts nobody

var m: Node
var i := 0
var s := {"hits": 0, "punches": 0, "kicks": 0, "swaps": 0, "throws": 0, "read_t": 0.0}
var ok_t := 0.0
var finished := false
var dummy: Fighter
var recruit: Fighter
var longsword_id := 0
var hands := []
var to_throw := {}
var strokes := {}

## A retry starts a new local match. Only the lesson id crosses the boundary.
static func _index(id: String) -> int:
	for j in STEPS.size():
		if STEPS[j].id == id:
			return j
	return 0

static func options(id := "move") -> Dictionary:
	var index := _index(id)
	var kit := {"main": "gladius", "off": "roundShield"}
	if index >= _index("both"):
		kit = {"main": "longsword", "off": ""}
	elif index >= _index("fists"):
		kit = {"main": "", "off": ""}
	return {"mode": "training", "tutorial": true, "training": {"enemy": "none", "respawn": false, "lesson_step": STEPS[index].id},
		"loadout_override": kit, "inventory_override": {}}

func _init(match_: Node) -> void:
	m = match_

func step() -> Dictionary:
	return STEPS[i] if i < STEPS.size() else {}

## How one of the player's keys reads ("W", "Space"): his own binding, else the default.
static func key_label(id: String) -> String:
	var b = Save.get_value("settings", {}).get("bindings", {})
	var code := str(b.get(id, "")) if b is Dictionary else ""
	if code == "":
		code = str(Data.controls.get("defaults", {}).get(id, ""))
	return PlayerInput.label_of(code)

func _key(id: String) -> String:
	return m.input.action_label(id) if m.input else key_label(id)

## A step's text in the player's language, their keys and buttons put in.
func text_of(st: Dictionary) -> String:
	if m.input:
		var prompt: String = m.input.tutorial_prompt(st.id)
		if prompt != "":
			return prompt
	var args := []
	for k in st.get("keys", []):
		args.append(_key(k))
	var lefty: bool = m.input != null and m.input.left_handed
	for b in st.get("mouse", []):
		args.append(Loc.t("LEFT" if (b == "main") != lefty else "RIGHT"))
	var tx := Loc.t(String(st.text))
	return tx % args if not args.is_empty() else tx

func _hint(st: Dictionary, f: Fighter) -> String:
	if not f.alive:
		return Loc.t("Pause and choose Retry step to reset this exercise.")
	if st.id == "both" and f.two_handed and longsword_id != 0 and longsword_id in _hands(f):
		return Loc.t("Both hands on the hilt.")
	if ok_t > 0.0:
		return text_of(st)
	var pair := _hands(f)
	var empty := pair == [0, 0]
	match st.id:
		"swap", "throw":
			if empty:
				return Loc.t("Press %s near a weapon to pick it up, or pause and choose Retry step.") % _key("grab")
			if st.id == "swap":
				if f.two_handed or f.grip_want:
					return Loc.t("Press %s to free your second hand first.") % _key("grip")
				return Loc.t("Press %s to swap hands, then swap back.") % _key("swap")
			if 0 in pair:
				return Loc.t("Hold %s to aim, then release to throw what you hold.") % _key("throw")
		"swing", "guard", "twist", "thrust":
			var side := "L" if st.id == "guard" else "R"
			var w = f.weapons.get(side)
			if not is_instance_valid(w) or w.is_shield != (side == "L"):
				var other = f.weapons.get("R" if side == "L" else "L")
				if is_instance_valid(other) and other.is_shield == (side == "L"):
					return Loc.t("Swap hands") + " · " + _key("swap")
				return Loc.t("Press %s near a weapon to pick it up, or pause and choose Retry step.") % _key("grab")
		"fists", "grab", "pickup", "both":
			if st.id == "both" and longsword_id != 0 and longsword_id in pair and 0 in pair:
				if f.grip_want or f.grip_wait > 0.0:
					return Loc.t("Keep the blade in front of you while your other hand takes the hilt.")
			elif not empty:
				return Loc.t("Throw the extra weapon with %s to free your hands.") % _key("throw")
			elif st.id == "both":
				return Loc.t("Press %s near the longsword to pick it up again.") % _key("grab")
	return text_of(st)

func view() -> Dictionary:
	if finished or i >= STEPS.size():
		return {"done": true, "title": "You are ready", "text": Loc.t("Next, the forge: how to make a weapon of your own."), "step": STEPS.size(), "total": STEPS.size(), "ok": true}
	var st := step()
	return {"title": st.title, "text": _hint(st, m.me.f), "step": i, "total": STEPS.size(), "ok": ok_t > 0.0}

func setup() -> void:
	i = _index(str(m.training.get("lesson_step", "")))
	if step().id != "fight":
		_spawn_dummy()
	if step().id == "both":
		longsword_id = _weapon_id(m.me.f.weapons.R)
	_begin(m.me.f)

func _spawn_dummy() -> void:
	var spot := Vector3(0, 0.02, -3.6)
	if spot.distance_to(m.me.f.torso.global_position) < 1.8:
		spot.z += 2.4
	var e = m.spawn_fighter({"kind": "npc", "name": Loc.t("Training dummy"), "loadout": {"main": "", "off": ""}, "team": Match.ENEMY_TEAM,
		"pos": spot, "yaw": 0.0, "mods": {"toughness": 3.0}, "color": 0xb08a5a})
	e.drive = func(_e): return {}
	e.harmless = true
	dummy = e.f

func _retire_dummy(f: Fighter) -> void:
	if not is_instance_valid(dummy):
		return
	if f.holding != null and f.holding.get("target") is Dictionary and f.holding.target.get("f") == dummy:
		m.social.let_go(f)
	var entry = m.entity_of(dummy)
	if entry:
		m.remove_corpse(entry)
	dummy = null

## Never retain a Weapon between ticks. Even a blade in hand can break and be freed.
static func _weapon_id(w) -> int:
	return w.get_instance_id() if is_instance_valid(w) and not w.is_queued_for_deletion() else 0

static func _hands(f: Fighter) -> Array:
	return [_weapon_id(f.weapons.R), _weapon_id(f.weapons.L)]

func _swap(f: Fighter) -> bool:
	var now := _hands(f)
	if now != hands:
		# A real hand-off may automatically take the haft in both hands again.
		# What matters is whether that second hand was free before the swap.
		if now == [hands[1], hands[0]] and not s.both:
			s.swaps += 1
		else:
			s.swaps = 0   # collected, lost or replaced a weapon: start with this pair
	hands = now
	s.both = f.two_handed or f.grip_want
	return s.swaps == 2

func _require_throws(f: Fighter) -> void:
	for wid in _hands(f):
		if wid:
			to_throw[wid] = true

func _thrown(f: Fighter) -> bool:
	_require_throws(f)
	for wid in to_throw.keys():
		var w = instance_from_id(wid)
		if is_instance_valid(w) and w.thrower == f and w.thrown_t > 0.0:
			to_throw.erase(wid)
			s.throws += 1
	return s.throws > 0 and to_throw.is_empty() and _hands(f) == [0, 0]

## Baselines belong to the exercise, never to earlier actions or the success chime.
func _begin(f: Fighter) -> void:
	var st := step()
	match st.id:
		"move":
			s.moved = 0.0
			s.pos = f.torso.global_position
		"look":
			s.turned = 0.0
			s.yaw = m.last_local_inp.get("look", {}).get("yaw")
		"jump":
			s.jumped = false
			s.crouch_t = 0.0
		"freelook": s.free_t = 0.0
		"swing", "fists":
			if st.id == "swing":
				s.hits = 0
			else:
				s.punches = 0
			strokes = {"R": Stroke.new(m.last_local_inp.get("main")), "L": Stroke.new(m.last_local_inp.get("off"))}
		"twist":
			s.twisted = 0.0
			s.twist = m.last_local_inp.get("twist")
		"thrust": s.thrust_t = 0.0
		"guard": s.guard_t = 0.0
		"kick": s.kicks = 0
		"swap":
			s.swaps = 0
			s.both = f.two_handed or f.grip_want
			hands = _hands(f)
		"throw":
			s.throws = 0
			to_throw.clear()
			_require_throws(f)
		"pickup":
			_place_longsword(f)
		"items":
			m.me.inventory[POT] = 1
		"fight":
			_retire_dummy(f)
			var spec: Dictionary = m.enemy_spec({"e": "recruit"}, 0, 1)
			spec.pos = Vector3(0, 0.05, 5.0)
			spec.diff = 0.45
			recruit = m.spawn_fighter(spec).f
	if st.has("read"):
		s.read_t = 0.0

## Release the dummy and clear loose training gear before G can target the wrong thing.
func _place_longsword(f: Fighter) -> void:
	if f.holding != null:
		m.social.let_go(f)
	for side in ["R", "L"]:
		f.cancel_reach(side)
		f.release(side)
	for w in m.combat.loose_weapons:
		if is_instance_valid(w):
			if w.stuck != null:
				w.unstick()
			w.queue_free()
	m.combat.loose_weapons.clear()
	var p := f.torso.global_position
	p.y = 0.0
	var ahead := Vector3(sin(f.yaw), 0.0, cos(f.yaw))
	var spot := p
	var best := -INF
	for angle in [0.85, -0.85, 0.0, 1.65, -1.65, PI]:
		var at := p + ahead.rotated(Vector3.UP, angle) * 1.25
		var gap := minf(Arena.RADIUS - at.length(), at.distance_to(dummy.torso.global_position) - 0.4)
		if gap > best:
			spot = at
			best = gap
		if best >= 1.1:
			break
	longsword_id = _weapon_id(m.spawn_loose_weapon(Data.preset("longsword"), spot + Vector3.UP * 0.35))

func _done(dt: float, inp: Dictionary, f: Fighter) -> bool:
	var st := step()
	if st.has("read"):
		s.read_t += dt
		return s.read_t >= st.read
	var p := f.torso.global_position
	match st.id:
		"move":
			s.moved += Vector2(p.x - s.pos.x, p.z - s.pos.z).length()
			s.pos = p
			return s.moved > 2.5
		"look":
			if inp.get("look") is Dictionary:
				var yaw := float(inp.look.yaw)
				if s.yaw != null:
					s.turned += absf(wrapf(yaw - float(s.yaw), -PI, PI))
				s.yaw = yaw
			return s.turned > 2.2
		"jump":
			s.jumped = s.jumped or inp.get("jump", false)
			if inp.get("crouch", false):
				s.crouch_t += dt
			return s.jumped and s.crouch_t > 0.3
		"freelook":
			if m.input and (m.input.free_look as Vector2).length() > 0.35:
				s.free_t += dt
			return s.free_t > 0.5
		"swing", "fists":
			strokes.R.sample(dt, inp, "R", "main", st.id == "fists")
			if st.id == "fists":
				strokes.L.sample(dt, inp, "L", "off", true)
			return s.hits >= 2 if st.id == "swing" else s.punches >= 2
		"twist":
			if inp.has("twist"):
				var tw := float(inp.twist)
				if s.twist != null and f.weapons.R and not f.weapons.R.is_shield:
					s.twisted += absf(wrapf(tw - float(s.twist), -PI, PI))
				s.twist = tw
			return s.twisted > 0.7
		"thrust":
			if not f.weapons.R or f.weapons.R.is_shield:
				return false
			if inp.get("depthOn", false):
				return float(inp.get("depth", 0.0)) > 0.6
			if float(inp.get("thrust", 0.0)) > 0.5:
				s.thrust_t += dt
			return s.thrust_t > 0.35
		"guard":
			if f.weapons.L and f.weapons.L.is_shield and inp.get("grabHands") in ["L", "both"] and float(inp.get("off", {}).get("y", 0.0)) > 0.35:
				s.guard_t += dt
			return s.guard_t > 0.8
		"kick":
			if (inp.get("kick", false) or inp.get("shove", false)) and p.distance_to(dummy.torso.global_position) < 2.2:
				s.kicks += 1
			return s.kicks > 0
		"swap": return _swap(f)
		"throw": return _thrown(f)
		"grab": return f.holding != null and f.holding.get("target") is Dictionary and f.holding.target.get("f") == dummy
		"pickup": return longsword_id != 0 and longsword_id in _hands(f)
		"both": return f.two_handed and longsword_id != 0 and _weapon_id(f.weapons[f.two_side]) == longsword_id
		"items": return int(m.me.inventory.get(POT, 0)) <= 0
		"crowd": return inp.get("taunt", false) or inp.get("emote", false)
		"fight":
			if is_instance_valid(recruit):
				var entry = m.entity_of(recruit)
				return entry != null and (not recruit.alive or m.yielded_out(entry))
	return false

func update(dt: float, inp: Dictionary) -> void:
	if finished or m.me == null or m.get_tree().paused:
		return
	var f: Fighter = m.me.f
	if not f.alive:
		return
	f.blood = maxf(f.blood, 60.0)
	if step().id != "fight":
		if not is_instance_valid(dummy) or not dummy.alive or dummy.is_queued_for_deletion():
			_retire_dummy(f)
			_spawn_dummy()
		dummy.blood = 100.0
	if ok_t > 0.0:
		ok_t = maxf(0.0, ok_t - dt)
		if ok_t <= 0.0:
			i += 1
			if i >= STEPS.size():
				finished = true
			else:
				_begin(f)
		return
	if _done(dt, inp, f):
		ok_t = 0.9
		m.sfx("bell", f.torso.global_position, 0.5)

## A controlled sweep can touch several parts on several physics ticks. Spend its
## single hit on first contact. Reversing the sweep or starting again rearms it.
class Stroke:
	var last
	var direction := Vector2.ZERO
	var remaining := 0.0
	var spent := false
	var held := false

	func _init(mark) -> void:
		last = mark

	func sample(dt: float, inp: Dictionary, side: String, hand: String, boxing: bool) -> void:
		remaining = maxf(0.0, remaining - dt)
		var active: bool = bool(inp.get("power", false)) and inp.get("grabHands") in [side, "both"]
		var mark = inp.get(hand)
		if active and last != null and mark != null:
			var delta := Vector2(mark.x - last.x, mark.y - last.y)
			if delta.length() > dt * 0.6:
				if not held or remaining == 0.0 or delta.normalized().dot(direction) < -0.5:
					spent = false
				direction = delta.normalized()
				remaining = 0.45
		if boxing and inp.get("jab" + side, false):
			remaining = 0.45
			spent = false
		held = active
		last = mark

	func hit() -> bool:
		if spent or remaining <= 0.0:
			return false
		spent = true
		return true

func on_hit(h: Dictionary) -> void:
	if finished or ok_t > 0.0 or not m.me or m.get_tree().paused or not is_instance_valid(dummy):
		return
	var f: Fighter = m.me.f
	if h.get("attacker") != f or h.get("char") != dummy or h.get("thrown", false) or h.get("kick", false) or float(h.get("J", 0.0)) <= 2.0:
		return
	if step().id == "swing":
		var w = h.get("weapon")
		if is_instance_valid(w) and w == f.weapons.R and not w.is_shield and strokes.R.hit():
			s.hits += 1
	elif step().id == "fists" and h.get("punch", false) and _hands(f) == [0, 0]:
		for side in ["R", "L"]:
			if h.get("att_part") == f.arm[side].fore and strokes[side].hit():
				s.punches += 1
