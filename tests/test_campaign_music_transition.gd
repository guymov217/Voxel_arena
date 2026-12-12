extends Node
## Track real AudioStreamPlayers throughout a transition. Counting only the
## loops left at the end missed the extra melodies at the start of each bout.
const Show := preload("res://scripts/game/campaign_performance.gd")
const Score := preload("res://scripts/game/campaign_score.gd")
var t

class TestMusic extends Music:
	var requested := ""

	func _start(p: String) -> void:
		requested = p

	func _prerender() -> void:
		pass

func _music() -> TestMusic:
	var mu := TestMusic.new()
	add_child(mu)
	# Distinct streams let us tell a pending cue from a menu or fight track.
	for mood in ["yard", "fight", "defeat", "beast", "boss", "temple", "hippodrome", "victory"]:
		mu.turn[mood] = -1
		mu.cache[mood] = Score.render("tension")
	return mu

func _single(mu: Music, seconds: float) -> void:
	var end := get_tree().create_timer(seconds)
	var max_count := 0
	while end.time_left > 0.0:
		await get_tree().process_frame
		max_count = maxi(max_count, mu.players.filter(func(p): return p.playing).size())
	t.check(max_count <= 1, "at most one melody throughout the handoff, observed %d" % max_count)

func test_yard_chapter_song_and_result_share_one_melody() -> void:
	var mu := _music()
	mu.set_state("yard")
	await _single(mu, 0.42)
	var intro := Score.render("theme1")
	mu.set_state("fight", false, intro)
	t.eq(mu.players[mu.active].stream, mu.cache.yard, "the yard releases first")
	await _single(mu, 0.34)
	var base: AudioStreamPlayer = mu.players[mu.active]
	t.check(base.playing and base.stream == intro, "chapter one-shot owns the player first")
	mu.set_volume(0.25)
	t.check(is_equal_approx(base.volume_linear, 0.25 * 0.52), "volume preserves the cue gain")
	mu.set_state("fight", false, intro)
	t.eq(mu.piece, "fight", "a duplicate host cue never advances the rotation")
	# Dummy audio and --fixed-fps need not advance at the same rate.
	base.stop()
	base.finished.emit()
	t.check(base.playing and base.stream == mu.cache.fight, "the battle only follows cue completion")
	await _single(mu, 0.5)
	t.check(is_equal_approx(base.volume_linear, 0.25 * 0.8), "the song uses the latest volume")
	mu.set_state("defeat")
	await _single(mu, 0.35)
	t.eq(mu.players[mu.active].stream, mu.cache.defeat, "the result has replaced the song")

func test_rapid_departure_cancels_the_pending_song() -> void:
	var mu := _music()
	mu.set_state("boss", false, Score.render("theme3"))
	var intro: AudioStreamPlayer = mu.players[mu.active]
	mu.set_state("yard")
	intro.finished.emit()
	mu.set_state("temple")
	mu.set_state("hippodrome")
	await _single(mu, 0.7)
	t.eq(mu.players[mu.active].stream, mu.cache.hippodrome, "old cue and requests cannot start again")
	mu.set_state("off")
	await _single(mu, 0.35)
	t.check(mu.players.all(func(p): return not p.playing), "silence cancels both transitions")

func test_cold_song_finishing_after_departure_never_takes_over() -> void:
	var mu := _music()
	mu.set_state("yard")
	await _single(mu, 0.45)
	var cold: AudioStream = mu.cache.fight
	mu.cache.erase("fight")
	mu.set_state("fight", false, Score.render("theme1"))
	t.eq(mu.requested, "fight", "an uncached fight schedules a load")
	await _single(mu, 0.35)
	t.check(mu.players.all(func(p): return not p.playing), "the yard is silent while the battle song loads")
	mu.set_state("victory")
	mu._rendered("fight", cold)
	await _single(mu, 0.45)
	t.eq(mu.players[mu.active].stream, mu.cache.victory, "a late load cannot start the old cue or fight")

func test_only_the_chapter_opens_with_music_and_drums_wait_for_the_base() -> void:
	var previous := Sfx.music
	var mu := _music()
	Sfx.music = mu
	Sfx._buses()
	var saved := {}
	for key in ["theme1", "theme2", "tension", "peak", "air_forest"]:
		var clip := Score.render(key)
		Sfx._cache_lock.lock()
		saved[key] = Sfx._cache.get("camp_" + key)
		Sfx._cache["camp_" + key] = clip
		Sfx._cache_lock.unlock()
	var m := Match.new()
	m.headless = true
	m.arena = Arena.new()
	m.add_child(m.arena)
	m.arena.theme = "twilight_forest"
	m.stage = 9
	var show := Show.new(m, true, false, true)
	add_child(show)
	show.set_process(false)
	t.eq(show.opening_music(), Sfx.campaign_clip("theme1"), "forest chapter cue")
	m.stage = 10
	t.eq(show.opening_music(), null, "no second melody for later fights")
	m.stage = 17
	t.eq(show.opening_music(), Sfx.campaign_clip("theme2"), "the next chapter has its own cue")
	m.story_practice = true
	t.eq(show.opening_music(), null, "practice never replays the opening")
	m.story_practice = false
	mu.set_state("beast", false, show.opening_music())
	show.check_mix = 20.0
	show.target = 2
	show._music(1.0)
	t.eq(show.tracks.keys(), ["air_forest"], "environment alone accompanies the opening")
	var base: AudioStreamPlayer = mu.players[mu.active]
	base.stop()
	base.finished.emit()
	show._music(1.0)
	t.check(show.tracks.has("peak") and show.tracks.peak.playing, "pressure can rise after the song starts")
	t.check(show.tracks.has("tension") and is_equal_approx(show.tracks.tension.pitch_scale, float(Music.STATES.beast.bpm) / 120.0), "drums follow the new song's tempo")
	mu.set_state("victory")
	show._music(0.1)
	t.check(show.tracks.values().all(func(p): return p.bus != "Music" or not p.playing), "no stale drums in the result")
	m.free()
	Sfx.music = previous
	Sfx._cache_lock.lock()
	for key in saved:
		if saved[key] != null:
			Sfx._cache["camp_" + key] = saved[key]
		else:
			Sfx._cache.erase("camp_" + key)
	Sfx._cache_lock.unlock()
