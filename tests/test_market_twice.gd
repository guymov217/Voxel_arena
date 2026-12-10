extends Node
## The trader sells the same ware twice in a row, the second time while the first is still flying into the bag (the owner, #139: "when I bought the Thunder pot twice at the shop in the
## campaign, the game crashed"; the debugger stopped on station_kit.gd: "Lambda capture at index 0 was freed", then "pulse: Cannot call method 'is_inside_tree' on a null value").
## The bag is drawn anew by the second purchase and the slot the first one flew to is gone with it: no error, and both are in the bag and paid for.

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

func test_a_ware_bought_twice_while_the_first_still_flies_is_no_error() -> void:
	Save.reset()
	Save.set_value("coins", 1000)
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	var fake := Match.new()
	fake.mode = "yard"
	add_child(fake)
	menu.match_ = fake
	# (Its picture there, as the game draws it: the purchase flies it into the bag.)
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.4, 0.3, 0.5))
	var keep = Thumbs.cache.get("item:thunderPot")
	Thumbs.cache["item:thunderPot"] = ImageTexture.create_from_image(img)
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
	t.check(catch.errors.is_empty(), "no error while the two fly into the bag %s" % str(catch.errors))
	t.eq(int(menu.kit().get("thunderPot", 0)), 2, "two thunder pots in the bag")
	t.eq(menu.coins(), 1000 - 2 * int(Data.shop.throwables.thunderPot.price), "and two paid for")
	if keep == null:
		Thumbs.cache.erase("item:thunderPot")
	else:
		Thumbs.cache["item:thunderPot"] = keep
	menu.match_ = null
	fake.queue_free()
	menu.queue_free()
	await _steps(2)
