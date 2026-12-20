extends Node

const Kit := preload("res://tests/e2e_kit.gd")
var t

class FighterStub extends Node:
	var alive := true

func test_respawn_poll_survives_a_freed_fighter() -> void:
	var entity := {"f": FighterStub.new()}
	var old_id := Kit.live_id(entity.f)
	var poll := func(): return Kit.respawned(entity, old_id)
	t.check(not poll.call(), "the original fighter does not count as a respawn")
	entity.f.free()
	t.check(not poll.call(), "the previous fighter was freed before the next snapshot")
	entity.f = null
	t.check(not poll.call(), "no fighter in the snapshot yet")
	entity.f = FighterStub.new()
	entity.f.alive = false
	t.check(not poll.call(), "a replacement must also be alive")
	entity.f.alive = true
	t.check(poll.call(), "the new live fighter counts as a respawn")
	t.check(not Kit.respawned(entity, 0), "without an original fighter a respawn cannot be proved")
	entity.f.free()
