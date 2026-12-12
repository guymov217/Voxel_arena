extends RefCounted
## A coat of dust on a healthy detailed surface. The mark lives in the part's
## drawing coordinates and expires with it, independently of saved wounds.

const PERIOD := 0.10
const MAX_DUST := 0.72
const RETAIN := 0.009

static func clear(f: Fighter) -> void:
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			_clear(p, p.fine.get("mi"))

static func update(f: Fighter, dt: float, terrain) -> void:
	var elapsed := float(f.get_meta("wear_elapsed", 0.0)) + dt
	f.set_meta("wear_elapsed", 0.0 if elapsed >= PERIOD else elapsed)
	if elapsed < PERIOD:
		return
	var ground := f.ground_level
	var can_gather := f.alive and not f.petrified and f.boss_key != "talos"
	if f is Beast:
		ground = f.ground_y
		can_gather = can_gather and f.ground_ok and not f.flying
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p):
			continue
		var coat := p.fine.get("mi") as MultiMeshInstance3D
		if not is_instance_valid(coat) or not coat.visible or p.missing or p.severed or p.hanging or p.fractured \
				or p.stone or p.hp < 99.95 or p.integrity < 1.0 or p.bleed > 0.0 or p.prosthetic != "" \
				or p == f.head or p.part_name.to_lower().contains("head") or p.part_name.begins_with("neck"):
			_clear(p, coat)
			continue
		var wet: bool = terrain != null and terrain.map_id == "marsh" and terrain.surface(Vector2(p.global_position.x, p.global_position.z)).x < 1.0
		_sample(p, ground, f.S, elapsed, can_gather and not wet, wet)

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
	if p.campaign_dust.w <= 0.0:
		return
	p.campaign_dust = Vector4.ZERO
	if is_instance_valid(coat):
		coat.set_instance_shader_parameter("campaign_dust", Vector4.ZERO)
