extends Node

var t
const Score := preload("res://scripts/game/campaign_score.gd")
const Pose := preload("res://scripts/game/boss_pose.gd")
const Cues := preload("res://scripts/ui/campaign_cues.gd")

func test_campaign_score_is_bounded_and_distinct() -> void:
	var unique := {}
	var motifs := {}
	for key in Score.bank():
		var wav := Score.render(key)
		var data := wav.data
		var loudest := 0
		for i in range(0, data.size(), 16):
			loudest = maxi(loudest, absi(data.decode_s16(i)))
		t.check(loudest > 650 and loudest <= 21200, "%s is audible without clipping" % key)
		t.eq(data.decode_s16(0), 0, "%s starts at zero" % key)
		t.eq(data.decode_s16(data.size() - 2), 0, "%s ends at zero" % key)
		if key.begins_with("call_"):
			unique[hash(data)] = true
		if key.begins_with("theme"):
			motifs[hash(data)] = true
		if key in ["tension", "peak"]:
			t.eq(wav.loop_end, 2 * Score.RATE, "four beats at the reference tempo")
	t.eq(unique.size(), 16, "a distinct voice for every boss")
	t.eq(motifs.size(), 8, "each chapter opens with its own line")
	for map_id in ArenaMap.EVOLUTION_MAPS:
		t.check(Score.AIR.has(map_id) and Score.SURFACE.has(map_id), "new maps have a surface and a soundscape")

func test_pressure_hysteresis_and_envelopes() -> void:
	var p := Music.Pressure.new()
	p.advance(0.45, 2)
	t.eq(p.layer, 0, "a brief rush leaves the mix alone")
	p.advance(0.06, 2)
	t.check(p.layer == 2 and p.peak > 0 and p.peak < 0.1, "pressure starts fading in after half a second")
	p.advance(0.94, 2)
	t.check(is_equal_approx(p.peak, 1.0) and is_equal_approx(p.tension, 1.0), "both layers rise in a second")
	p.advance(3.9, 0)
	p.advance(0.1, 1)
	p.advance(3.8, 1)
	t.eq(p.layer, 2, "the full four seconds have to be stable")
	p.advance(0.2, 1)
	t.check(p.layer == 1 and p.peak < 1 and p.peak > 0 and p.tension == 1, "only the peak eases off")

func test_zero_and_mute_silence_buses() -> void:
	var old := {"volume": Sfx.volume, "muted": Sfx.muted}
	Sfx._buses()
	var mu := Music.new()
	add_child(mu)
	var sfx := AudioServer.get_bus_index("SFX")
	var crowd := AudioServer.get_bus_index("Crowd")
	var music := AudioServer.get_bus_index("Music")
	Sfx.configure({"volume": 0.0})
	mu.set_volume(0.0)
	t.check(AudioServer.is_bus_mute(sfx) and AudioServer.is_bus_mute(crowd) and AudioServer.is_bus_mute(music), "zero includes crowd, music and SFX")
	Sfx.configure({"muted": true, "volume": 0.7})
	mu.set_volume(0.7)
	mu.set_muted(true)
	t.check(AudioServer.is_bus_mute(sfx) and AudioServer.is_bus_mute(music), "mute overrides restored levels")
	Sfx.priority(3.0)
	t.check(is_equal_approx(Sfx.warning_time, 1.2) and is_equal_approx(AudioServer.get_bus_volume_db(music), -5.0), "priority time and attenuation are bounded")
	Sfx._process(1.21)
	t.eq(AudioServer.get_bus_volume_db(crowd), 0.0, "the background returns even when there are no stands")
	mu.set_muted(false)
	Sfx.configure(old)

func test_entry_skip_warning_pose_and_rescue() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "campaign", "stage": 8, "bout": 8, "evolution": true, "headless": true, "hazards": [], "decrees": []})
	var e = m.enemies()[0]
	var f: Fighter = e.f
	var show = m.presentation
	t.check(not show.waiting and show.pending.is_empty(), "headless pilots have no forced camera")
	show.pending = f.boss_key
	t.check(show.preflight(0.01) and show.waiting and show.remaining <= 2.5, "the first visit holds control briefly")
	t.check(f.boss_key in Save.get_value("intro_seen", []), "the next attempt has no wait")
	show.votes[1] = true
	t.check(not show.preflight(0.01) and not show.waiting and not Net.sim_held, "local skip restores simulation")
	var at := f.torso.global_transform
	f.boss_warn("pounce", 0.72)
	t.eq(show.heard, 1, "one event starts the cue")
	show.receive({"k": "danger", "seq": 1}, f.torso.global_position)
	t.eq(show.heard, 1, "a retransmission does not repeat it")
	Pose.signal_pose(f, 0.55, 0.04)
	t.check(at.is_equal_approx(f.torso.global_transform) and is_equal_approx(f.boss_warn_t, 0.72), "poses move drawings only")
	t.eq(Cues.caption("pounce"), Loc.t("Charge"), "the caption describes the same event")
	t.check(not show.contact(1, "R", 0.0, 1.0, 0.0), "no step while spawning")
	show.contact(1, "R", 0.1, 1.0, 0.02)
	show.contact(1, "L", 0.1, 1.0, 0.02)
	t.check(show.contact(1, "R", 0.0, 1.0, 0.1), "one real contact")
	t.check(not show.contact(1, "L", 0.0, 1.0, 0.2) and not show.contact(1, "R", 0.0, 1.0, 0.4), "one source cannot double or repeat a planted step")
	m.spectacle.clutch(m.me.f)
	m.time = 7.9
	m.spectacle.clutch(m.me.f)
	t.eq(m.spectacle.last_rescue, 0.0, "the whole arena shares one response window")
	m.time = 8.1
	m.spectacle.clutch(m.me.f)
	t.eq(m.spectacle.last_rescue, 8.1, "a later comeback can be heard")
