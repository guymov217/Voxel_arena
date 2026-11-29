extends Node
## The player's word on how hard a campaign bout was (BoutFeedback): kept in his save, changed until he goes on, counted by stage, written as a table to copy; and the report's three
## buttons, the options' table and the diagnostic report that carry it.

var t

func _menu() -> Node:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	return menu

func _steps(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _report(won := true) -> Dictionary:
	return {"won": won, "secs": 83.0, "rows": [
		{"name": "Aulus", "kills": 2, "dmg": 120, "hurt": 40, "big": 30, "cut": 1, "limbs": 0, "lifts": 0, "fav": 40, "earned": 12},
		{"name": "Cassia", "kills": 1, "dmg": 60, "hurt": 90, "big": 20, "cut": 0, "limbs": 1, "lifts": 1, "fav": 25, "earned": 3}],
		"purse": {"each": 60, "base": 50, "rounds": 0, "crowd": 10, "fav": 0, "favourite": ""}}

# ---------- What is kept ----------

func test_a_verdict_is_kept_with_its_bout_and_changed_when_the_same_bout_is_rated_again() -> void:
	var list := BoutFeedback.rate([], 1001, 3, BoutFeedback.HARD, true, 83.4, 2)
	t.eq(list.size(), 1, "one verdict")
	t.eq(list[0], {"id": 1001, "st": 3, "v": 1, "won": true, "t": 83, "n": 2}, "with the stage, the bout's seconds and the men in the party")
	list = BoutFeedback.rate(list, 1001, 3, BoutFeedback.RIGHT, true, 83.4, 2)
	t.eq(list.size(), 1, "the same bout rated again is the same verdict")
	t.eq(int(list[0].v), 0, "with the new word")
	list = BoutFeedback.rate(list, 1002, 4, BoutFeedback.EASY, false, 20.0, 1)
	t.eq(list.size(), 2, "another bout is another")
	t.eq(BoutFeedback.verdict_of(list, 1001), 0, "the verdict of a bout, to show on its buttons")
	t.eq(BoutFeedback.verdict_of(list, 1002), -1, "each its own")
	t.eq(BoutFeedback.verdict_of(list, 777), 99, "none for a bout not rated")
	t.eq(BoutFeedback.verdict_of(list, 0), 99, "and none for no bout")
	list = BoutFeedback.rate(list, 0, 5, 1, true, 10.0, 1)
	list = BoutFeedback.rate(list, 0, 5, 1, true, 10.0, 1)
	t.eq(list.size(), 4, "a bout with no id is never taken for another")

func test_a_save_is_read_with_care_and_keeps_the_last_three_hundred() -> void:
	var junk := [5, "x", null, {}, {"st": 0, "v": 0}, {"st": 3, "v": 2}, {"st": 3, "v": "hard"}, {"st": 1000, "v": 0}, {"st": 3.0, "v": 1.0, "id": 5.0, "t": 12.9, "n": 99, "won": true}, {"st": NAN, "v": 0}]
	var got := BoutFeedback.clean(junk)
	t.eq(got.size(), 1, "only a verdict is kept: %s" % str(got))
	t.eq(got[0], {"id": 5, "st": 3, "v": 1, "won": true, "t": 12, "n": 8}, "numbers from a save (JSON gives floats) are whole and sane")
	t.eq(BoutFeedback.clean(null), [], "no save, no verdicts")
	t.eq(BoutFeedback.clean("x"), [], "a save that is not a list")
	var many := []
	for i in 350:
		many = BoutFeedback.rate(many, 1000 + i, 1 + i % 5, i % 3 - 1, i % 2 == 0, 30.0, 1)
	t.eq(many.size(), BoutFeedback.KEEP, "the last ones are kept")
	t.eq(int(many[0].id), 1050, "the oldest went first")

func test_the_verdicts_are_counted_by_stage() -> void:
	var list := []
	list = BoutFeedback.rate(list, 1, 2, BoutFeedback.EASY, true, 40.0, 1)
	list = BoutFeedback.rate(list, 2, 2, BoutFeedback.EASY, true, 60.0, 1)
	list = BoutFeedback.rate(list, 3, 2, BoutFeedback.HARD, false, 30.0, 2)
	list = BoutFeedback.rate(list, 4, 5, BoutFeedback.RIGHT, true, 90.0, 1)
	list = BoutFeedback.rate(list, 5, 1, BoutFeedback.HARD, true, 20.0, 1)
	var rows := BoutFeedback.by_stage(list)
	t.eq(rows.map(func(r): return int(r.st)), [1, 2, 5], "in stage order, only those rated")
	var two: Dictionary = rows[1]
	t.eq([two.n, two.easy, two.right, two.hard, two.won, two.secs], [3, 2, 0, 1, 2, 43], "stage 2: three rated, two easy, one hard, two won, a mean of 43 s")
	t.eq(BoutFeedback.totals(list), {"n": 5, "easy": 2, "right": 1, "hard": 2, "won": 4}, "and the total")
	t.check(absf(BoutFeedback.lean(two) - (-1.0 / 3.0)) < 0.001, "the stage leans a third towards too easy")
	t.eq(BoutFeedback.lean(rows[0]), 1.0, "all found stage 1 too hard")
	t.eq(BoutFeedback.lean({}), 0.0, "nothing said, no lean")
	t.eq(BoutFeedback.totals([]), {"n": 0, "easy": 0, "right": 0, "hard": 0, "won": 0}, "no verdicts")

func test_the_table_is_plain_english_to_copy() -> void:
	t.eq(BoutFeedback.table_text([]), "", "nothing to say, nothing written")
	var list := BoutFeedback.rate([], 1, 2, BoutFeedback.EASY, true, 65.0, 1)
	list = BoutFeedback.rate(list, 2, 2, BoutFeedback.HARD, false, 75.0, 1)
	var lines := BoutFeedback.table_text(list).split("\n")
	t.eq(lines.size(), 3, "a heading, a row to the stage, the total: %s" % str(lines))
	t.check(lines[0].begins_with("stage") and lines[0].contains("rated") and lines[0].contains("mean time"), "the heading")
	t.check(lines[1].strip_edges().begins_with("2") and lines[1].contains("1:10"), "stage 2, a mean of 1:10: %s" % lines[1])
	t.check(lines[2].begins_with("total"), "the total at the foot")
	t.eq(lines[0].length(), lines[1].length(), "the columns are in line")

# ---------- The report's buttons ----------

func test_the_report_asks_how_the_bout_was_and_keeps_the_word_until_he_goes_on() -> void:
	var menu := _menu()
	await _steps(2)
	Save.set_value("bout_feedback", [])
	menu.report_info = {"report": _report(), "title": "Stage 3 cleared", "stage": 3, "fb_id": 4242}
	menu.show_screen("report")
	await _steps(3)
	var row: Node = menu.find_child("Verdict", true, false)
	t.check(row != null, "the report has the question")
	var b0: Button = menu.find_child("Verdict0", true, false)
	var b1: Button = menu.find_child("Verdict1", true, false)
	var b2: Button = menu.find_child("Verdict2", true, false)
	t.check(b0 != null and b1 != null and b2 != null, "and its three answers")
	t.eq([b0.text, b1.text, b2.text], BoutFeedback.LABELS, "too easy, just right, too hard")
	t.check(not b0.button_pressed and not b1.button_pressed and not b2.button_pressed, "none is picked at first")
	t.eq(Save.get_value("bout_feedback", []), [], "and nothing is kept")
	b2.pressed.emit()
	var kept := BoutFeedback.clean(Save.get_value("bout_feedback", []))
	t.eq(kept.size(), 1, "the word is kept at once")
	t.eq(kept[0], {"id": 4242, "st": 3, "v": 1, "won": true, "t": 83, "n": 2}, "with the stage, whether it was won, how long it took and the party's size")
	t.check(b2.button_pressed and not b0.button_pressed and not b1.button_pressed, "the answer is shown picked")
	b1.pressed.emit()
	kept = BoutFeedback.clean(Save.get_value("bout_feedback", []))
	t.check(kept.size() == 1 and int(kept[0].v) == 0, "he changes his mind: the same verdict, the new word")
	t.check(b1.button_pressed and not b2.button_pressed, "and the buttons follow")
	# The same report drawn again shows what he said.
	menu.show_screen("report")
	await _steps(3)
	t.check((menu.find_child("Verdict1", true, false) as Button).button_pressed, "drawn again, the answer is still picked")
	menu.report_info = {}
	menu.queue_free()
	Save.set_value("bout_feedback", [])

func test_a_lost_bout_is_rated_as_lost() -> void:
	var menu := _menu()
	await _steps(2)
	Save.set_value("bout_feedback", [])
	menu.report_info = {"report": _report(false), "title": "You fall", "stage": 7, "fb_id": 9}
	menu.show_screen("report")
	await _steps(3)
	(menu.find_child("Verdict2", true, false) as Button).pressed.emit()
	var kept := BoutFeedback.clean(Save.get_value("bout_feedback", []))
	t.check(kept.size() == 1 and not bool(kept[0].won) and int(kept[0].st) == 7, "the verdict says the party fell, at stage 7")
	menu.report_info = {}
	menu.queue_free()
	Save.set_value("bout_feedback", [])

# ---------- The options' table, and the diagnostic report ----------

func test_the_options_list_what_he_said_to_copy_and_to_clear() -> void:
	var menu := _menu()
	await _steps(2)
	Save.set_value("bout_feedback", [])
	menu.options_tab = "game"
	menu.show_screen("options")
	await _steps(2)
	t.check(menu.find_child("FeedbackTable", true, false) == null, "nothing said: no table")
	var list := BoutFeedback.rate([], 1, 2, BoutFeedback.EASY, true, 65.0, 1)
	list = BoutFeedback.rate(list, 2, 3, BoutFeedback.HARD, false, 75.0, 1)
	Save.set_value("bout_feedback", list)
	menu.show_screen("options")
	await _steps(2)
	var box: TextEdit = menu.find_child("FeedbackTable", true, false)
	t.check(box != null and box.text == BoutFeedback.table_text(list) and not box.editable, "the table, to read")
	var sum: Label = menu.find_child("FeedbackSummary", true, false)
	t.check(sum != null and String(sum.text).contains("2") and String(sum.text).contains("1"), "and a line that counts: %s" % (sum.text if sum != null else "-"))
	t.check(menu.find_child("FeedbackCopy", true, false) is Button, "a button to copy it")
	var clear: Button = menu.find_child("FeedbackClear", true, false)
	clear.pressed.emit()
	await _steps(2)
	t.eq(Save.get_value("bout_feedback", []), [], "and one to start again")
	t.check(menu.find_child("FeedbackTable", true, false) == null, "the table is gone")
	menu.queue_free()

func test_the_diagnostic_report_carries_what_he_said() -> void:
	var text := BoutFeedback.table_text(BoutFeedback.rate([], 1, 2, BoutFeedback.HARD, true, 65.0, 1))
	t.check(text.contains("total"), "(the table the report writes)")
	var src := FileAccess.get_file_as_string("res://scripts/diag/diag.gd")
	t.check(src.contains("BoutFeedback.table_text"), "the diagnostic test's report writes the table of verdicts")
