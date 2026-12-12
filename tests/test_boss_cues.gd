extends Node

var t

func _foe(m: Match, at: Vector3, boss: bool) -> Dictionary:
	var entry = m.spawn_fighter({"kind": "bot", "name": "Foe", "loadout": {}, "team": Match.ENEMY_TEAM, "pos": at, "yaw": PI, "boss": boss})
	entry.erase("bot")
	entry.drive = func(_e): return {}
	return entry

func test_boss_tells_take_over_the_enemy_plate_only_during_the_warning() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "decrees": [], "hazards": []})
	var hud := Hud.new(m)
	add_child(hud)
	var origin: Vector3 = m.me.f.torso.global_position
	var ordinary := _foe(m, origin + Vector3(1.5, 0, 0), false)
	var boss := _foe(m, origin + Vector3(5, 0, 0), true)
	var f: Fighter = boss.f
	f.boss_phase = 1
	await get_tree().physics_frame
	hud._process(0.0)
	t.check(hud.plate_target == ordinary.f and not hud.boss_strip.visible, "an idle boss does not take focus from a nearer fighter")

	f.boss_warn_kind = "heavy"
	f.boss_warn_len = 1.0
	f.boss_warn_t = 0.75
	hud._process(0.0)
	t.check(hud.plate_target == f and hud.boss_strip.visible, "a heavy wind-up shows its boss even with a closer enemy")
	t.check(hud.boss_cue == Hud.BossCue.WINDUP and is_equal_approx(hud.boss_cue_fill, 0.25), "the wind-up meter fills toward the strike")

	f.boss_phase = 2
	f.boss_warn_t = 0.0
	f.boss_open_t = 0.6
	hud._process(0.0)
	t.check(hud.boss_phase == 2 and hud.boss_phase_glow > 0.0, "a phase advance highlights its next diamond")
	t.check(hud.boss_cue == Hud.BossCue.OPEN and is_equal_approx(hud.boss_cue_fill, 1.0), "the counter window begins with a full meter")
	f.boss_open_t = 0.3
	hud._process(0.0)
	t.check(hud.boss_cue == Hud.BossCue.OPEN and is_equal_approx(hud.boss_cue_fill, 0.5), "the counter meter drains as the opening closes")

	f.boss_open_t = 0.0
	hud._process(2.0)
	t.check(hud.plate_target == ordinary.f and not hud.boss_strip.visible and hud.boss_open_max == 0.0, "the normal plate returns without keeping a stale boss cue")

func test_boss_sound_bank_contains_two_distinct_bounded_cues() -> void:
	var alert := Sfx._make("boss_warn")
	var fury := Sfx._make("boss_fury")
	t.check(alert.get_length() > 0.3 and alert.get_length() < 0.5 and fury.get_length() > 0.7 and fury.get_length() < 1.0, "the preparation and phase stingers are short and distinct")
	for stream in [alert, fury]:
		var samples: PackedByteArray = stream.data
		var peak := 0
		for i in range(0, samples.size(), 48):
			peak = maxi(peak, absi(samples.decode_s16(i)))
		t.check(peak > 1000 and peak <= 22400, "each cue has audible samples beneath the shared sound bank peak")
