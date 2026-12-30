extends Node
## Idle posing on interpolated drawing transforms. Warned attacks use the
## existing BossPose pass, including its original state and locked direction.

# Beast._dragon_life already animates the dragon through its joints.
# A second idle applied about the centre of each mesh made the neck and
# wings snap back whenever the velocity crossed the idle threshold.
const TYPES := ["hydra", "cerberus", "elephant", "manticore", "griffin", "phoenix", "basilisk",
	"cyclops", "polyphemus", "minotaur", "titan", "medusa"]
var actor: Node3D
var species := ""
var clock := 0.0

func _process(dt: float) -> void:
	if not is_instance_valid(actor) or not actor.alive or actor.state != "stand" or actor.petrified \
			or actor.boss_warn_t > 0.0 or actor.boss_open_t > 0.0 or actor.stagger > 0.22 or not actor.visible:
		return
	var torso = actor.torso
	if not _whole(torso):
		return
	var velocity: Vector3 = torso.linear_velocity
	if Vector2(velocity.x, velocity.z).length_squared() > 0.70:
		return
	var beast: bool = actor.get("species") != null
	if beast:
		if actor.flying or actor.down_t > 0.0 or actor.hug != null or actor.breath_t > 0.0 \
				or actor.jaw_t > 0.0 or not actor.wind.is_empty() \
				or String(actor.ai.mode) not in ["stalk", "rest", "recover", "snarl"]:
			return
	elif actor.holding != null or actor.throw_anim != null or actor.stamina < 10.0 \
			or actor.power_now or actor.kick_timer > 0.0 or actor.swing_hold.R > 0.0 or actor.swing_hold.L > 0.0 \
			or actor.thrust_amt.R > 0.02 or actor.thrust_amt.L > 0.02:
		return
	clock = fposmod(clock + dt * 1.65, TAU)
	var wave := sin(clock)
	match species:
		"hydra", "cerberus":
			for i in actor.heads.size():
				var head = actor.heads[i]
				var fraction := float(i) / maxf(1.0, float(actor.heads.size() - 1))
				var pulse := sin(clock - fraction * PI)
				if species == "hydra":
					_pose(head, Vector3(0.045 * pulse, 0.034 * (fraction - 0.5), 0),
						Vector3.UP * (0.033 * (fraction - 0.5) + 0.010 * pulse))
				else:
					_pose(head, Vector3(0.028 * pulse, (fraction - 0.5) * 0.10, 0.028 * pulse))
		"elephant":
			_pose(actor.head, Vector3(0.028 * wave, 0.028 * cos(clock), 0))
			_pose(actor.by_name.get("trunk"), Vector3(0.052 * wave, 0.04 * cos(clock), 0))
			_pose(actor.by_name.get("trunkTip"), Vector3(0.085 * wave, 0.054 * cos(clock), 0))
		"manticore":
			for i in 4:
				var link: String = ["tail", "tail2", "tail3", "stinger"][i]
				_pose(actor.by_name.get(link), Vector3(-0.055 + 0.036 * sin(clock - i * 0.4), 0, 0))
		"griffin", "phoenix":
			_wings(0.036 if species == "griffin" else 0.044)
		"basilisk":
			_pose(actor.by_name.get("crest"), Vector3(-0.047 * wave, 0.024 * cos(clock), 0))
			_pose(actor.head, Vector3(0.024 * wave, 0.028 * cos(clock), 0))
		"cyclops":
			_pose(torso, Vector3(-0.032, 0, 0))
			_pose(actor.head, Vector3(0.019 * wave, 0, 0))
		"polyphemus":
			_pose(torso, Vector3(0.060 + 0.015 * wave, 0, 0))
			_pose(actor.head, Vector3(0.058, 0, 0), Vector3.DOWN * 0.014)
		"minotaur":
			_pose(actor.head, Vector3(0.048 + 0.023 * wave, 0, 0))
			_pose(torso, Vector3(0.035, 0, 0))
		"titan":
			_pose(actor.by_name.get("upperArmL"), Vector3(0, 0, -0.040 - 0.012 * wave))
		"medusa":
			_pose(actor.head, Vector3(0.018 * wave, 0.041 * cos(clock), 0.018 * wave))

func _wings(strength: float) -> void:
	for wing in actor.wings:
		var left: bool = String(wing.part_name).ends_with("L")
		var k := sin(clock + (0.30 if left else 0.0))
		_pose(wing, Vector3(0, 0, k * strength * (-1.0 if left else 1.0)))

static func _whole(part) -> bool:
	return is_instance_valid(part) and part.hp > 0.0 and not (part.missing or part.severed or part.hanging or part.fractured or part.stone)

func _pose(part, angles: Vector3, offset := Vector3.ZERO) -> void:
	if _whole(part):
		var local := Transform3D(Basis.from_euler(angles), offset * float(actor.S))
		part._draw_at(part.get_global_transform_interpolated() * local)
