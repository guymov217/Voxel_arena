extends Node

var t
const DT := 1.0 / 120.0

func _world() -> TestWorld:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	return w

func test_poison_does_not_refresh_frost_on_a_fighter_or_beast() -> void:
	var w := _world()
	var man := w.fighter(Vector3.ZERO, 0.0, {})
	var beast := Beast.new()
	w.add_child(beast)
	beast.build_beast("hydra", Vector3(6, 0.2, 0), 0.0, {"seed": 7})
	for f: Fighter in [man, beast]:
		# Three frames of ice left. A fresh dose of poison on each frame.
		f.slow(3.0 * DT, 0.45)
		for i in 3:
			f.slow(3.0, 0.7)
			t.check(f.slow_factor == 0.45 and is_equal_approx(f.slow_timer, (3 - i) * DT),
				"only the original frost remains on frame %d" % i)
			f.control(DT, {})
		t.check(f.slow_factor == 0.7 and is_equal_approx(f.slow_timer, 3.0 - DT),
			"poison keeps only its own time after the frost expires")
	w.queue_free()

func test_stronger_slow_wears_off_and_healing_clears_pending_effects() -> void:
	var w := _world()
	var f := w.fighter(Vector3.ZERO, 0.0, {})
	f.slow(6.0 * DT, 0.7)
	f.slow(2.0 * DT, 0.45)
	f.control(DT, {})
	f.slow(3.0 * DT, 0.45)
	f.slow(DT, 0.45)
	t.check(f.slow_factor == 0.45 and is_equal_approx(f.slow_timer, 3.0 * DT),
		"a fresh frost refreshes without stacking or shortening the stronger slow")
	for i in 3:
		f.control(DT, {})
	t.check(f.slow_factor == 0.7 and is_equal_approx(f.slow_timer, 2.0 * DT),
		"the earlier poison kept counting down while covered by frost")
	f.control(3.0 * DT, {})
	t.check(f.slow_timer == 0.0 and f.slow_factor == 1.0, "a long step expires the last effect")
	f.slow(3.0, 0.7)
	f.slow(1.0, 0.45)
	f.bind_wounds()
	f.slow(DT, 0.8)
	t.check(f.slow_factor == 0.8, "a new effect after healing starts cleanly")
	f.control(DT, {})
	t.check(f.slow_timer == 0.0 and f.slow_factor == 1.0, "healed poison and ice stay gone")
	w.queue_free()

func test_petrification_pauses_overlapping_slows() -> void:
	var w := _world()
	var f := w.fighter(Vector3.ZERO, 0.0, {})
	f.slow(5.0 * DT, 0.7)
	f.slow(2.0 * DT, 0.45)
	f.control(DT, {})
	f.petrified = true
	for i in 8:
		f.control(DT, {})
	t.check(f.slow_factor == 0.45 and is_equal_approx(f.slow_timer, DT),
		"the last frame of frost waits while turned to stone")
	f.petrified = false
	f.control(DT, {})
	t.check(f.slow_factor == 0.7 and is_equal_approx(f.slow_timer, 3.0 * DT),
		"the poison under it waited too")
	for i in 3:
		f.control(DT, {})
	t.check(f.slow_timer == 0.0 and f.slow_factor == 1.0, "only moving time counts")
	w.queue_free()
