extends Node

var t

func test_the_build_tag_changes_with_arena_configuration() -> void:
	var configuration := Net._arena_configuration()
	var digest := Net._arena_config_digest(configuration)
	t.eq(Net._arena_config_digest(configuration.duplicate(true)), digest, "a copy of the same configuration gets the same signature")
	t.check(Net.build_tag().ends_with("." + digest), "the arena signature is in the advertised build tag")
	var altered := configuration.duplicate(true)
	altered.layout.LAIR_MARKED_SIZE.y += 0.5
	t.check(Net._arena_config_digest(altered) != digest, "changing breakable cover height changes the signature")
	altered = configuration.duplicate(true)
	altered.terrain.LAVA_PERIOD += 1.0
	t.check(Net._arena_config_digest(altered) != digest, "changing a timed hazard changes the signature")
	altered = configuration.duplicate(true)
	altered.terrain.LavaImpact.ROCK_RADIUS += 0.1
	t.check(Net._arena_config_digest(altered) != digest, "changing the rock contact radius changes the signature")

func test_moved_temple_props_are_part_of_the_room_tag_only() -> void:
	var cover := Net._temple_cover().duplicate(true)
	var digest := Net._arena_config_digest(cover)
	t.check(Net.build_tag().ends_with("." + digest + "." + Net.arena_digest()), "room tag includes cover alongside the saved practice signature")
	cover.jars[1].x -= 1.0
	t.check(Net._arena_config_digest(cover) != digest, "moving an amphora changes the room signature")
	t.eq(Net.arena_digest(), Net._arena_config_digest(Net._arena_configuration()), "practice still checks the original configuration")

func test_the_host_turns_away_a_matching_version_with_different_arenas() -> void:
	var tag := Net.build_tag()
	var version := tag.substr(0, tag.rfind("."))
	var changed := Net._arena_configuration().duplicate(true)
	changed.layout.MAPS.frozen_lake["half"] = Vector2(20.0, 15.0)
	var mismatch := version + "." + Net._arena_config_digest(changed)
	var admitted := []
	var on_join := func(id, _info): admitted.append(id)
	Net.peer_joined.connect(on_join)
	Net.transport = "test"
	Net._receive("hello", {"name": "Different arena", "ver": mismatch}, 91)
	Net._receive("hello", {"name": "No signature", "ver": version}, 92)
	t.eq(admitted, [], "no room entry, seat or fighter was granted for incompatible arena data")
	Net._receive("hello", {"name": "Matching arena", "ver": tag}, 93)
	t.eq(admitted, [93], "an identical build is still admitted")
	Net.peer_joined.disconnect(on_join)
	Net.peers.erase(93)
	for id in [91, 92, 93]:
		Net._rate.erase(id)
	Net.transport = ""
	Net._receive("kicked", {"why": "version", "ver": mismatch}, 1)
	t.eq(Net.leave_reason, Loc.t("The host's game is another version (%s; yours is %s): update the game and join again.") % [mismatch, tag], "the guest sees the existing localized version-mismatch message")
	Net.leave_reason = ""
