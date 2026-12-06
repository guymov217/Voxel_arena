extends Node
## The ten timers of a stump's stream (VoxelPart.add_stream) hold no effects object. The owner's forge crash: leaving the forge's trial in the arena freed the effects (Fx) with the match, and every timer that
## fired after it logged "Lambda capture at index 1 was freed" (ten of them for a stump, twice over). Found by cutting a man's forearm off under a window, freeing the match straight after and waiting out the
## timers: ten of the errors with the effects held by the lambdas (the commit before), none with each timer asking for the effects when it fires (Fx.current, checked). The test of a freed capture is the
## engine's own log, which the headless tests cannot read (and a headless match draws no stream), so what is checked here is what the fix is made of: the lambda holds the part by a weak reference and
## takes the effects when it runs.

var t

func test_the_stream_timers_ask_for_the_effects_when_they_fire() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/voxel/voxel_part.gd")
	var a := src.find("func add_stream(")
	var b := src.find("## A step of the part's bleeding", a)
	t.check(a > 0 and b > a, "add_stream is found")
	if a > 0 and b > a:
		var body := src.substr(a, b - a)
		var timers := body.find("create_timer(")
		t.check(timers > 0, "it sets timers")
		var after := body.substr(timers)
		t.check(after.find("var fx_now = Fx.current") >= 0, "a timer asks for the effects when it runs")
		t.check(after.find("fx_.") < 0 and after.find("fx_ ") < 0, "and holds none of its own (no `fx_` in the timers' lambda)")
		t.check(after.find("weakref(self)") >= 0 or body.find("weakref(self)") >= 0, "the part is held weakly")
