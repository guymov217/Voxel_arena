extends Node
## Presentation only. The host owns the short entry countdown. Every attack
## uses the combat clock already maintained and replicated by Fighter.
const Score := preload("res://scripts/game/campaign_score.gd")
const Pose := preload("res://scripts/game/boss_pose.gd")
const INTRO := 2.35
var m
var surface := "sand"
var ambience := ""
var pressure := Music.Pressure.new()
var tracks := {}
var _rhythm_base: AudioStream
var pending := ""
var actor_id := -1
var remaining := 0.0
var skipped := false
var votes := {}
var waiting := false
var restored := false
var normal_view := Transform3D.IDENTITY
var seq := 0
var heard := 0
var light: OmniLight3D
var expression := Pose.FaceMotion.new()
var reduced := false
var victory := 0.0
var planted := {}
var last_step := {}
var next_ember := 0.0
var check_mix := 0.0
var target := 0
var contact_time := 0.0
var entry_key := ""
var visuals_on := true
var audio_on := true

func _init(match_, automatic: bool, show_visuals := true, play_audio := true) -> void:
	m = match_
	visuals_on = show_visuals
	audio_on = play_audio
	process_priority = 90
	var theme := String(m.arena.theme)
	surface = Score.SURFACE.get(theme, "sand")
	ambience = Score.AIR.get(theme, "")
	reduced = bool(Save.get_value("settings", {}).get("reduced_flashes", false))
	if audio_on and not ambience.is_empty() and not m.headless:
		Sfx.ambience(false)
	entry_key = "coop_intro_seen" if m.coop else "intro_seen"
	if not visuals_on or m.role == "guest" or automatic or m.headless or not m._has_screen():
		return
	var seen = Save.get_value(entry_key, [])
	var rounds: Array = m.stage_info.get("rounds", [])
	if not rounds.is_empty():
		for foe in rounds[0]:
			var key := String(foe.get("beast", foe.get("e", "")))
			if foe.get("boss", false) and Voices.SIGNATURES.has(key) and (not seen is Array or key not in seen):
				pending = key
				break

func _send(data: Dictionary, at := Vector3.ZERO) -> void:
	if m.role == "host":
		data.p = [at.x, at.y, at.z]
		Net.send_all("fx", data, true)

## Both the two-gate entrance and the standalone boss introduction use
## the same discovery record. Never play the two shots back to back.
func mark_introduced() -> void:
	var seen = Save.get_value(entry_key, [])
	var saved: Array = seen.duplicate() if seen is Array else []
	if not pending.is_empty() and not saved.has(pending):
		saved.append(pending)
		Save.set_value(entry_key, saved)
	pending = ""

func preflight(dt: float) -> bool:
	if not pending.is_empty():
		for e in m.entities:
			if is_instance_valid(e.f) and e.f.boss_key == pending:
				mark_introduced()
				begin(e.id)
				_send({"k": "entry", "id": actor_id})
				break
		if not waiting and m.coming > 0:
			_freeze(true)
			return true
		pending = ""
		if not waiting:
			_freeze(false)
	if not waiting:
		return false
	remaining = maxf(0.0, remaining - dt / maxf(0.01, Engine.time_scale))
	if m.role != "guest" and (remaining <= 0.0 or unanimous()):
		_send({"k": "entry_end"})
		release()
		return false
	_freeze(true)
	return true

func begin(id: int) -> void:
	actor_id = id
	remaining = INTRO
	waiting = true
	_freeze(true)
	if is_instance_valid(m.cam):
		normal_view = m.cam.global_transform
	var f = actor()
	if audio_on and f and not m.headless:
		Sfx.foley("call_" + f.boss_key, f.torso.global_position, 0.85, 0.92, true)

func _freeze(on: bool) -> void:
	PhysicsServer3D.set_active(not on)
	Net.sim_held = on

func actor():
	var e = m.entity_by_id(actor_id)
	return e.f if e != null and is_instance_valid(e.f) else null

func unanimous() -> bool:
	if not votes.has(1):
		return false
	if m.role == "host":
		for e in m.humans():
			if e.kind == "remote" and Net.peers.has(e.peer) and not votes.has(e.peer):
				return false
	return true

func vote(peer: int, id: int) -> void:
	if m.role == "host" and waiting and id == actor_id and Net.peers.has(peer):
		votes[peer] = true

func _input(event: InputEvent) -> void:
	if not waiting or skipped or not event.is_pressed() or event.is_echo():
		return
	if not ((event is InputEventKey and event.keycode == KEY_SPACE) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A)):
		return
	get_viewport().set_input_as_handled()
	skipped = true
	_restore_view()
	if m.role == "guest":
		Net.send_host("entry_skip", {"id": actor_id})
	else:
		votes[1] = true

func _restore_view() -> void:
	expression.clear_motion()
	if waiting and not restored and is_instance_valid(m.cam):
		m.cam.global_transform = normal_view
	restored = true

func release() -> void:
	if waiting or not pending.is_empty():
		_restore_view()
		waiting = false
		pending = ""
		_freeze(false)
		PlayerInput.release_held()
		# _process latches one-shot actions even while the match clock waits.
		# Drain them without advancing the fight, so A / Space cannot also jump.
		if is_instance_valid(m.input):
			m.input.sample(0.0)

func _introduce(f, progress: float) -> void:
	if not is_instance_valid(m.cam) or skipped or not is_instance_valid(f.torso):
		return
	normal_view = m.cam.global_transform
	var focus: Vector3 = f.torso.global_position
	if Pose.intact(f.head):
		focus = focus.lerp(f.head.global_position, 0.45)
	var facing: Vector3 = f.torso.global_basis.z
	if m.me and is_instance_valid(m.me.f):
		facing = m.me.f.torso.global_position - focus
	facing.y = 0.0
	if facing.length_squared() < 0.001:
		return
	facing = facing.normalized().rotated(Vector3.UP, lerpf(-0.32, 0.22, progress))
	var dist := clampf(2.55 * float(f.S), 2.5, 9.5)
	var origin := focus + facing * dist + Vector3.UP * dist * (0.11 - progress * 0.14)
	var shot := Transform3D(Basis.IDENTITY, origin).looking_at(focus)
	var k := smoothstep(0.0, 0.1, progress) * smoothstep(0.03, 0.24, remaining / INTRO)
	m.cam.global_transform = normal_view.interpolate_with(shot, k)

func warning(f: Fighter) -> void:
	seq += 1
	var entity = m.entity_of(f)
	var part := String(f.get_meta("cue_part", "")) if f.boss_warn_kind in ["bite", "gore", "sting", "swipe"] else ""
	var data := {"k": "danger", "seq": seq, "id": entity.id if entity else -1, "part": part,
		"key": f.boss_key, "duration": f.boss_warn_len, "kind": f.boss_warn_kind}
	var lead = f.by_name.get(part, f.head)
	var at: Vector3 = lead.global_position if Pose.intact(lead) else f.torso.global_position
	receive(data, at)
	_send(data, at)

func receive(data: Dictionary, at: Vector3) -> void:
	match data.k:
		"entry":
			if m.role == "guest" and actor_id < 0:
				begin(int(Net.num(data.get("id"), -1.0)))
		"entry_end":
			release()
		"rescue":
			react(at)
		"danger":
			var id := int(Net.num(data.get("seq")))
			if id <= heard:
				return
			heard = id
			var e = m.entity_by_id(int(Net.num(data.get("id"), -1.0)))
			var part := String(data.get("part", ""))
			if e and is_instance_valid(e.f):
				e.f.set_meta("cue_part", part)
			if m.headless or not audio_on:
				return
			var key := String(data.get("key", ""))
			var seconds := maxf(0.08, Net.num(data.get("duration")))
			Sfx.priority(seconds)
			var pitch := clampf(0.55 / seconds, 0.84, 1.55)
			if key == "hydra":
				pitch *= 0.85 + 0.08 * part.to_int()
			Sfx.foley("call_" + key, at, 1.0, pitch, true)
			if key == "giant" and data.get("kind", "") in ["throw", "boulder"]:
				m.sfx("scrape", at, 0.6)
			elif key == "titan" and e and is_instance_valid(e.f):
				var shield = e.f.weapons.get("L")
				if is_instance_valid(shield) and shield.is_shield and e.f.hand_works("L"):
					Sfx.foley("step_metal", shield.global_position, 0.52)
			elif key in ["lion", "nemean", "cerberus"]:
				m.sfx("growl", at, 0.36 if key == "lion" else 0.52)

func react(at: Vector3) -> void:
	if audio_on:
		m.sfx("cheer" if ambience.is_empty() else "grunt", at, 0.85)

func finish(won: bool) -> void:
	expression.clear_motion()
	release()
	if audio_on and not m.headless:
		Sfx.priority(0.0)
	if light:
		light.visible = false
	for track in tracks.values():
		if track.bus == "Music":
			track.stop()
	if visuals_on and won and m.stage < 64:
		victory = 1.1

func _request() -> int:
	if m.me == null or not is_instance_valid(m.me.f):
		return 0
	var me = m.me.f
	if me.alive and me.vitality() < 0.3:
		return 2
	var count := 0
	var level := 0
	for e in m.enemies():
		var f = e.f
		if not is_instance_valid(f) or not f.alive or f.petrified or e.get("beaten", false) or e.get("harmless", false):
			continue
		if f.enraged:
			return 2
		level = maxi(level, f.boss_phase - 1)
		if me.torso.global_position.distance_squared_to(f.torso.global_position) <= 16.0 and not f.is_beaten() and not m.yielded_out(e):
			count += 1
	return maxi(level, 1 if count >= 2 else 0)

## Only the first bout of each eight-stage chapter opens with its melody.
## Pass it once to Music. A late bank load must never interrupt a battle song.
func opening_music() -> AudioStream:
	if not audio_on or m.story_practice or (m.stage - 1) % 8 != 0:
		return null
	var index := clampi(floori(float(m.stage - 1) / 8.0), 0, Score.THEMES.size() - 1)
	return Sfx.campaign_clip("theme" + str(index))

func _track(key: String, gain: float, bus: String, bpm := 0.0) -> void:
	var player: AudioStreamPlayer = tracks.get(key)
	if gain <= 0.0:
		if player != null and player.playing:
			player.stop()
		return
	if player == null:
		var clip := Sfx.campaign_clip(key)
		if clip == null:
			return
		player = AudioStreamPlayer.new()
		player.stream = clip
		player.bus = bus
		add_child(player)
		tracks[key] = player
	player.volume_linear = gain
	if player.playing:
		return
	if bpm > 0.0:
		player.pitch_scale = bpm / 120.0
		var base: AudioStreamPlayer = Sfx.music.players[Sfx.music.active]
		player.play(fmod(base.get_playback_position() * player.pitch_scale, 2.0))
	else:
		player.play()

func _music(dt: float) -> void:
	var music := Sfx.music
	if not music or m.hold:
		return
	if not ambience.is_empty():
		_track("air_" + ambience, Sfx.volume * 0.34, "Crowd")
	# Rhythm only belongs to the selected battle song. Wait through the yard
	# fade and the optional chapter opening, then start on its actual beat.
	var base: AudioStreamPlayer = music.players[music.active]
	var current: AudioStream = null
	if not m.over and music.state in ["fight", "beast", "boss", "temple", "hippodrome"] and base.playing and base.stream == music.cache.get(music.piece):
		current = base.stream
	if _rhythm_base != current:
		_rhythm_base = current
		for key in ["tension", "peak"]:
			if tracks.has(key):
				tracks[key].stop()
	if current == null:
		return
	check_mix -= dt
	if check_mix <= 0.0:
		check_mix = 0.1
		target = _request()
	pressure.advance(dt, target)
	var bpm := float(Music.STATES[music.piece].bpm)
	_track("tension", music.volume * 0.44 * pressure.tension, "Music", bpm)
	_track("peak", music.volume * 0.48 * pressure.peak, "Music", bpm)

func contact(source, part, height: float, scale_: float, now: float) -> bool:
	if height > 0.06 * scale_:
		planted[part] = false
	elif height < 0.024 * scale_:
		var touched := not bool(planted.get(part, true))
		planted[part] = true
		if touched and now - float(last_step.get(source, -1.0)) >= 0.15:
			last_step[source] = now
			return true
	return false

func material_at(sole: Vector3) -> String:
	# A dry causeway through the marsh and rough, broken ice should
	# sound like the ground under that foot, even mid-stride.
	if surface in ["water", "ice", "lava"] and m._evolution_terrain != null:
		var area = m._evolution_terrain
		if area.surface(Vector2(sole.x, sole.z)) == Vector2.ONE:
			if surface == "water":
				return "wood"
			if surface == "lava" or surface == "ice":
				return "stone"
	return surface

func _steps(f: Fighter) -> void:
	if f.state != "stand" or (f is Beast and f.flying):
		return
	for pair in f.soles():
		var part: VoxelPart = pair[0]
		if not Pose.intact(part):
			continue
		var sole: Vector3 = pair[1]
		sole.y = f._box_low(part) if f is Beast else (part.global_transform * Vector3(0, -4.0 * Fighter.V * f.S, 0)).y
		var floor_y: float = f.ground_y if f is Beast and f.ground_ok else f.ground_level
		if contact(f, part, sole.y - floor_y, f.S, m.time):
			var gain := clampf(0.32 * f.S, 0.18, 0.82)
			Sfx.foley("step_" + material_at(sole), sole, gain, Voices.pitch_of(f))

func _process(dt: float) -> void:
	if m.headless or m.hold or (m.killcam and m.killcam.playing):
		return
	if audio_on:
		_music(dt)
	if light:
		light.visible = false
	if waiting:
		var f = actor()
		if f and not skipped:
			var progress := 1.0 - remaining / INTRO
			_introduce(f, progress)
			_tell(f, progress, dt, true)
		return
	if m.over:
		if victory > 0.0:
			victory = maxf(0.0, victory - dt)
			for e in m.humans():
				if is_instance_valid(e.f):
					Pose.salute(e.f, sin(PI * victory / 1.1))
		return
	contact_time -= dt
	var face_active := false
	for e in m.entities:
		var f = e.f
		if not is_instance_valid(f) or not f.alive or f.petrified:
			continue
		if audio_on and contact_time <= 0.0 and Sfx.music:
			_steps(f)
		if not visuals_on or f.boss_phase <= 0:
			continue
		if f.boss_warn_t > 0.0 and f.boss_warn_len > 0.0:
			var progress := clampf(1.0 - f.boss_warn_t / f.boss_warn_len, 0.0, 1.0)
			_tell(f, progress, dt, false)
			face_active = face_active or (f.boss_key in ["cyclops", "medusa"] and Pose.intact(f.head))
		elif f.boss_key == "talos" and f.boss_open_t > 0.0:
			Pose.heel(f)
	if not face_active:
		expression.clear_motion()
	if contact_time <= 0.0:
		contact_time = 0.025
	if audio_on and m.ashes and not m.ashes.heaps.is_empty() and m.time >= next_ember:
		var phase := sin(float(m.time) * 9.0)
		Sfx.foley("embers", m.ashes.heaps[0].p, 0.56, 1.0 + 0.23 * phase)
		next_ember = m.time + 0.43 + 0.15 * phase

func _tell(f: Fighter, progress: float, dt: float, entry: bool) -> void:
	Pose.signal_pose(f, progress, dt, entry)
	if f.boss_key in ["cyclops", "medusa"] and Pose.intact(f.head):
		expression.show(f, progress)
	if not reduced and f.boss_key in ["dragon", "phoenix", "nemean"]:
		if not light:
			light = OmniLight3D.new()
			add_child(light)
		Pose.glow(f, progress, light)
