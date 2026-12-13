extends Node
## Two quick purchases used to leave the first animation pointing at a freed bag slot (#139).
## Both purchases must complete and the updated quantity must remain on screen.

var t

class Catch extends Logger:
	var errors := PackedStringArray()
	var lock := Mutex.new()
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		lock.lock()
		errors.append("%s:%d %s %s %s" % [file, line, function, code, rationale])
		lock.unlock()
	func _log_message(_message: String, _error: bool) -> void:
		pass

func _steps(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func test_a_ware_bought_twice_while_the_first_slot_animates() -> void:
	Save.reset()
	Save.set_value("coins", 1000)
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	var fake := Match.new()
	fake.mode = "yard"
	add_child(fake)
	menu.match_ = fake
	await _steps(3)
	menu.show_screen("market")
	await _steps(5)
	var ms: MarketScreen = null
	for n in menu.find_children("*", "VBoxContainer", true, false):
		if n is MarketScreen:
			ms = n
	t.check(ms != null, "the market is open")
	ms._pick("thunderPot")
	await _steps(2)
	var catch := Catch.new()
	OS.add_logger(catch)
	ms._buy()
	await _steps(3)
	ms._buy()
	await get_tree().create_timer(1.2).timeout
	OS.remove_logger(catch)
	t.check(catch.errors.is_empty(), "no error when the bag is rebuilt %s" % str(catch.errors))
	t.eq(int(menu.kit().get("thunderPot", 0)), 2, "two thunder pots in the bag")
	t.eq(menu.coins(), 1000 - 2 * int(Data.shop.throwables.thunderPot.price), "and two paid for")
	var bag := ms.bag_host.get_child(0)
	var idx: int = bag.get_meta("order").find("thunderPot")
	if t.check(idx >= 0, "thunder pots have a numbered slot"):
		var slot: Control = bag.get_meta("slots")[idx]
		t.eq(slot.get_node("Quantity").text, "×2", "the second redraw shows both pots")
		t.eq(slot.get_node("ModelPreview").get_meta("preview_key"), "item:thunderPot", "the new slot still depicts the thunder pot")
	menu.match_ = null
	fake.queue_free()
	menu.queue_free()
	await _steps(2)
