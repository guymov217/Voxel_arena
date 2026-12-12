extends Node

var t

func test_a_phased_fighter_appends_its_status_after_unchanged_base_fields() -> void:
	var host := Fighter.new()
	add_child(host)
	var part := VoxelPart.new()
	host.add_child(part)
	host.parts.append(part)
	part.fracture = 1
	var legacy := host.status_packed()
	t.eq(legacy.size(), 7, "unphased fighters keep their previous packet size")
	t.eq(legacy[6], PackedByteArray([1, 0, 0]), "the base fracture field is unchanged")
	host.boss_phase = 2
	host.boss_warn_kind = "overhead"
	host.boss_warn_t = 0.517
	host.boss_warn_len = 0.860
	host.boss_open_t = 1.245
	var wire: Array = bytes_to_var(var_to_bytes(host.status_packed()))
	t.eq(wire.slice(0, 7), legacy, "the optional boss field follows the original fields")
	t.eq(wire.size(), 8, "one optional field on the wire")
	var guest := Fighter.new()
	add_child(guest)
	guest.apply_status(wire)
	t.eq(guest.boss_phase, 2, "host phase reaches the guest")
	t.eq(guest.boss_warn_kind, "overhead", "the warning identifier reaches the guest")
	t.check(is_equal_approx(guest.boss_warn_t, 0.517) and is_equal_approx(guest.boss_warn_len, 0.860) and is_equal_approx(guest.boss_open_t, 1.245), "the three presentation timers round-trip to a millisecond")
	guest.apply_status(legacy)
	t.eq([guest.boss_phase, guest.boss_warn_kind, guest.boss_warn_t, guest.boss_warn_len, guest.boss_open_t], [0, "", 0.0, 0.0, 0.0], "a legacy packet clears earlier boss presentation")

func test_a_beast_keeps_its_jaw_slot_with_or_without_a_phase() -> void:
	var host := Beast.new()
	add_child(host)
	host.jaw_t = 0.31
	var legacy := host.status_packed()
	t.eq(legacy.size(), 8, "an unphased beast keeps the previous wire shape")
	host.boss_phase = 3
	host.boss_warn_kind = "breath"
	host.boss_warn_t = 0.40
	host.boss_warn_len = 0.65
	var wire: Array = bytes_to_var(var_to_bytes(host.status_packed()))
	t.eq(wire.slice(0, 8), legacy, "a phased beast leaves the numeric jaw field where old guests read it")
	t.eq(wire.size(), 9, "one optional field after the jaw")
	var guest := Beast.new()
	add_child(guest)
	guest.apply_status(wire)
	t.check(is_equal_approx(guest.jaw_t, 0.31), "the jaw motion still reaches a current guest")
	t.eq([guest.boss_phase, guest.boss_warn_kind], [3, "breath"], "the boss status reaches the same guest")
	guest.apply_status(legacy)
	t.eq([guest.boss_phase, guest.boss_warn_kind], [0, ""], "a legacy beast packet clears boss presentation")

func test_a_malformed_boss_field_does_not_pin_a_warning() -> void:
	var guest := Fighter.new()
	add_child(guest)
	guest.boss_phase = 1
	guest.boss_warn_kind = "slash"
	guest.boss_warn_t = 0.5
	var wire := guest.status_packed()
	wire[7] = PackedByteArray([3, 255])
	guest.apply_status(wire)
	t.eq([guest.boss_phase, guest.boss_warn_kind, guest.boss_warn_t], [0, "", 0.0], "an incomplete trailer is ignored and clears stale warning state")
