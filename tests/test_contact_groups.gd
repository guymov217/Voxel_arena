extends Node
## Inspect the groups just before applying damage. Keep each contact point's
## impulse, the first point of the highest rank and the order of first contact.

var t

class Recorder extends Combat:
	func _blow(g: Dictionary) -> Dictionary:
		return g

	func _clang(g: Dictionary, out: Array) -> void:
		out.append(g)

class Blade extends Weapon:
	func box_for_shape(shape_idx: int) -> Dictionary:
		return {"type": "point" if shape_idx == 1 else "edge", "mat": "iron"}

class Shell extends VoxelPart:
	var other_part: VoxelPart
	func host_part(shape_idx: int) -> VoxelPart:
		return other_part if shape_idx == 1 else self

func _shell() -> Shell:
	var shell := Shell.new()
	add_child(shell)
	shell.fighter = Fighter.new()
	add_child(shell.fighter)
	shell.other_part = VoxelPart.new()
	add_child(shell.other_part)
	shell.other_part.fighter = shell.fighter
	shell.skin_shapes.append(CollisionShape3D.new())
	shell.add_child(shell.skin_shapes[0])
	return shell

func test_contacts_keep_weapon_rank_shell_host_and_clash_order() -> void:
	var combat := Recorder.new()
	var blade := Blade.new()
	var shield := Weapon.new()
	for node in [combat, blade, shield]:
		add_child(node)
	var shell := _shell()
	combat.pending = [
		[blade, shell, 0, 0, Vector3.LEFT, 1.0],
		[blade, shell, 0, 0, Vector3.UP, 2.0],
		[blade, shell, 1, 0, Vector3.RIGHT, 4.0],
		[blade, shield, 0, 0, Vector3.DOWN, 5.0],
		[blade, shell, 1, 0, Vector3.DOWN, 8.0],
		[blade, shell, 1, 1, Vector3.UP, 16.0],
		[blade, shield, 1, 0, Vector3.UP, 9.0],
		[blade, shell, 0, 0, Vector3.ZERO, 32.0],
	]
	var groups := combat.process_contacts(0.0)
	if t.eq(groups.size(), 3, "two hosts and a clash"):
		t.eq([groups[0].vic, groups[0].J, groups[0].type, groups[0].p], [shell, 47.0, "point", Vector3.RIGHT], "first point beats all edges and retains every impulse")
		t.eq([groups[1].clang, groups[1].J, groups[1].sa], [true, 9.0, 1], "the strongest clash stays in the original position")
		t.eq([groups[2].vic, groups[2].J], [shell.other_part, 16.0], "the neighbouring shell has a separate blow")

func test_reversed_body_pair_checks_host_and_reconsiders_after_trap() -> void:
	var combat := Recorder.new()
	var shell := _shell()
	var tooth := VoxelPart.new()
	tooth.fighter = Fighter.new()
	tooth.def = {"point": true}
	var trap := Weapon.new()
	var thrown := Weapon.new()
	for node in [combat, tooth, tooth.fighter, trap, thrown]:
		add_child(node)
	trap.is_hazard = true
	trap.on_struck = func(_p, _j, _by): tooth.fighter.alive = false
	thrown.thrown_t = 1.0
	combat.vel[tooth.get_instance_id()] = [Vector3.UP * 5.0, Vector3.ZERO]
	combat.pending = [
		[shell, tooth, 0, 0, Vector3.LEFT, 1.0],
		[shell, tooth, 1, 0, Vector3.UP, 2.0],
		[shell, tooth, 1, 2, Vector3.RIGHT, 4.0],
		[trap, thrown, 0, 0, Vector3.ZERO, 5.0],
		[shell, tooth, 1, 2, Vector3.DOWN, 8.0],
	]
	var groups := combat.process_contacts(0.0)
	if t.eq(groups.size(), 2, "a faster second body strikes both hosts"):
		t.eq([groups[0].vic, groups[0].J], [shell, 1.0], "shape on the first body selects the host")
		t.eq([groups[1].vic, groups[1].J], [shell.other_part, 6.0], "the trap invalidates the previous strike")
