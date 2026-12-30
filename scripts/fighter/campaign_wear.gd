extends RefCounted
## A coat of dust on a healthy detailed surface. The mark lives in the part's
## drawing coordinates and expires with it, independently of saved wounds.

enum { SAND, MUD, SOOT, SCRAPE }
const PERIOD := 0.10
const MAX_DUST := 0.72
const RETAIN := 0.009

static func clear(f: Fighter) -> void:
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			_clear(p, p.fine.get("mi"))

static func update(f: Fighter, dt: float, terrain, map_id := "") -> void:
	var elapsed := float(f.get_meta("wear_elapsed", 0.0)) + dt
	f.set_meta("wear_elapsed", 0.0 if elapsed >= PERIOD else elapsed)
	if elapsed < PERIOD:
		return
	var ground := f.ground_level
	var marsh: bool = terrain != null and terrain.map_id == "marsh"
	var near_wall := false
	if is_instance_valid(f.torso):
		var center := f.torso.global_position
		near_wall = center != ArenaMap.limit(map_id, center, 1.45 * f.S)
	var can_gather := f.alive and not f.petrified and f.boss_key != "talos"
	if f is Beast:
		ground = f.ground_y
		can_gather = can_gather and f.ground_ok and not f.flying
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p):
			continue
		var coat := p.fine.get("mi") as MultiMeshInstance3D
		if not is_instance_valid(coat) or not coat.visible or p.missing or p.severed or p.hanging or p.fractured \
				or p.stone or p.prosthetic != "" \
				or p == f.head or p.part_name.to_lower().contains("head") or p.part_name.begins_with("neck"):
			_clear(p, coat)
			continue
		# Fire reduces part HP immediately. Keep soot around the burn, but
		# never on exposed tissue or blood (filtered per voxel in the shader).
		if can_gather and not p.spots.is_empty() and _soot(p):
			continue
		if p.residue_kind != SOOT and (p.hp < 99.95 or p.integrity < 1.0 or p.bleed > 0.0):
			_clear(p, coat)
			continue
		if can_gather and near_wall and p.has_meta("armor") and _scrape(p, map_id):
			continue
		# Skip joints far above the ground when there's no active mark.
		if p.campaign_dust.w <= 0.0 and p.global_position.y > ground + p.half_ext.length() + 0.18 * f.S:
			continue
		var wet: bool = marsh and p.global_position.y < ground + p.half_ext.y + 0.16 * f.S and terrain.surface(Vector2(p.global_position.x, p.global_position.z)).x < 1.0
		if wet and can_gather:
			var local := p.global_basis.orthonormalized().transposed() * Vector3.DOWN
			mark(p, local * p.half_ext * 0.60, MUD, 0.64)
		elif p.residue_kind != SAND:
			if p.campaign_dust.w <= elapsed * 0.052 + 0.004:
				_clear(p, coat)
			else:
				p.campaign_dust.w -= elapsed * 0.052
		else:
			_sample(p, ground, f.S, elapsed, can_gather and map_id not in ["lava_cave","frozen_lake"], false)

static func mark(p: VoxelPart, local: Vector3, kind: int, strength: float) -> void:
	p.residue_kind = kind
	p.campaign_dust = Vector4(local.x, local.y, local.z, clampf(strength, 0.0, MAX_DUST))

static func _soot(p: VoxelPart) -> bool:
	for spot in p.spots:
		if spot.kind == "fire" and spot.t > 0.0:
			mark(p, spot.lp, SOOT, 0.65)
			return true
	return false

static func _scrape(p: VoxelPart, map_id: String) -> bool:
	var pos := p.global_position
	var ray := pos - ArenaMap.limit(map_id, pos, p.half_ext.length() + 0.03)
	if ray.length_squared() < 0.000001:
		return false
	var local := p.global_basis.orthonormalized().transposed() * ray.normalized()
	var gap := p.half_ext.length() - ray.length()
	if gap > local.abs().dot(p.half_ext) or p.linear_velocity.length_squared() < 0.81:
		return false
	mark(p, local * p.half_ext, SCRAPE, 0.68)
	return true

static func _sample(p: VoxelPart, ground: float, size: float, dt: float, can_gather: bool, wet: bool) -> void:
	var dust := p.campaign_dust
	var down := p.global_basis.orthonormalized().transposed() * Vector3.DOWN
	var extent := p.half_ext
	var v := p.linear_velocity
	var speed := Vector2(v.x, v.z).length()
	var impact := maxf(0.0, -v.y - 0.45)
	var clearance := p.global_position.y - down.abs().dot(extent) - ground
	var pickup := 0.0
	if can_gather and clearance <= 0.04 * size and clearance >= -0.28 * size and speed + impact > 0.32 * size:
		pickup = minf(0.32, 0.10 * speed + 0.14 * impact) * dt
		# The inside edge of the bounding support lands close to the fine skin.
		# Fit the center mostly along the first contact axis, away from empty corners.
		var anchor := extent * Vector3(clampf(down.x * 1.55, -0.86, 0.86),
			clampf(down.y * 1.55, -0.86, 0.86), clampf(down.z * 1.55, -0.86, 0.86))
		var last := Vector3(dust.x, dust.y, dust.z)
		if dust.w < 0.08 or last.distance_squared_to(anchor) < 0.04 * size * size:
			last = anchor if dust.w < 0.08 else last.lerp(anchor, 0.18)
			dust = Vector4(last.x, last.y, last.z, dust.w)
	var amount := clampf(dust.w + pickup - dt * (0.06 if wet else RETAIN), 0.0, MAX_DUST)
	if amount < 0.004 and pickup <= 0.0:
		_clear(p, p.fine.get("mi"))
	else:
		p.campaign_dust = Vector4(dust.x, dust.y, dust.z, amount)

static func _clear(p: VoxelPart, coat: MultiMeshInstance3D) -> void:
	p.residue_kind = SAND
	if p.campaign_dust.w <= 0.0:
		return
	p.campaign_dust = Vector4.ZERO
	p.show_residue(coat, Vector4.ZERO)
