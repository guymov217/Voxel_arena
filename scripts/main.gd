extends Node
## Entry point: the menu, or the test suite (`godot --headless --path godot -- --test [name]`).

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--control-half"):
		Match.control_half = true   # (experimental, off by default: a man's control every other step, scripts/game/match.gd)
	if args.has("--control-threads"):
		Match.control_threads = true   # (experimental, off by default: the men's controls on the worker threads, scripts/game/match.gd; before the tests and probes, which can be run with it)
	if args.has("--test"):
		var runner = load("res://tests/runner.gd").new()
		add_child(runner)
		var i := args.find("--test")
		runner.run(args[i + 1] if args.size() > i + 1 else "")
		return
	if args.has("--probe"):
		# (A trailer is filmed in the game's own look, whatever this PC's player picked in his
		# Options: the classic blocks on low graphics filmed old men into the new trailer, user.)
		if OS.get_environment("FORCE_LOOK") != "":
			Physique.forced = OS.get_environment("FORCE_LOOK")
		var probe = load("res://tests/%s.gd" % (args[args.find("--probe") + 1] if args.size() > args.find("--probe") + 1 else "probe")).new()
		add_child(probe)
		return
	if args.has("--diag"):
		# The diagnostic test (tools/diagnose.bat): everything measured in one run, one report (scripts/diag/diag.gd).
		add_child(load("res://scripts/diag/diag.gd").new())
		return
	if args.has("--diag-phase"):
		# One part of it, in a game of its own. The room's is played beside the menu, which is built below as ever.
		add_child(DiagPhase.new())
		if DiagPhase.kind_of(args) != "room":
			return
	if args.has("--steam-check"):
		_steam_check()
		return
	# Steam on this PC alone, for two windows of the game to see each other's public rooms (multiplayer_public_rooms.bat): `-- --fake-steam <folder> <name> <port>`.
	# The folder plays Valve's servers and the port is the one the two windows' bytes go over (tests/steam_loopback.gd, which a built game does not carry).
	if args.has("--fake-steam"):
		var fi := args.find("--fake-steam")
		var folder: String = args[fi + 1] if args.size() > fi + 1 else OS.get_user_data_dir().path_join("fake_steam")
		var who: String = args[fi + 2] if args.size() > fi + 2 else "Gladiator"
		var fport: int = int(args[fi + 3]) if args.size() > fi + 3 and String(args[fi + 3]).is_valid_int() else 17777
		if ResourceLoader.exists("res://tests/steam_loopback.gd"):
			load("res://tests/steam_loopback.gd").install(folder, 76561198000000000 + (who.hash() % 100000), who, fport)
		else:
			push_warning("--fake-steam: this build has no stand-in for Steam (tests/steam_loopback.gd)")
	# The player's language (Options, else the system's): the tests and probes above stay in the
	# game's own English.
	if not args.has("--diag-phase"):
		Loc.apply()   # (a part of the diagnostic test stays in the game's own English)
		# The stance (Options, Game) is the light one unless the player has said otherwise: the tests, the probes and the
		# diagnostic test (its parts too) go on as men always stood, their numbers being compared from one build to the next.
		Fighter.stance_default_word = "light"
	# A player's start opens with the boot splash's picture brought to life (scripts/ui/intro.gd). The menu is
	# built when it has played, behind its last still frame, which hides the stall the build makes; the tests,
	# the probes (above) and headless runs go straight on.
	var intro_script = load("res://scripts/ui/intro.gd")
	if intro_script.wanted(args):
		var intro = intro_script.new()
		add_child(intro)
		await intro.covered
	var menu = load("res://scripts/ui/menu.gd").new()
	add_child(menu)

## `-- --steam-check`: what this game finds of Steam (steam_check.bat), in the console, in a window and in
## user://steam_check.txt, so that on one's own PC the library, the client, the multiplayer extension and the lobby
## calls can be seen to be there before two people try a room. Exit 0 when Steam multiplayer is ready, nothing it calls is MISSING and the live test of a room did not FAIL.
func _steam_check() -> void:
	var lines: Array = Net.steam_report()
	if Net.steam_available():
		print("Live test of a room, a few seconds...")
		lines += await Net.steam_selftest()
	var text := "\n".join(lines)
	print(text)
	var f := FileAccess.open("user://steam_check.txt", FileAccess.WRITE)
	if f:
		f.store_string(text + "\n")
		f.close()
	if DisplayServer.get_name() != "headless":
		OS.alert(text, "WRECKSMITH: Steam check")
	get_tree().quit(0 if Net.steam_available() and not text.contains("MISSING") and not text.contains("FAILED") else 1)
