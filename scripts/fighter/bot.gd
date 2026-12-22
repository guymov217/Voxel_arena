class_name Bot
extends RefCounted
## Bot brain: produces the same input the player produces (ai.js). Personalities change how a
## bot approaches, which attacks it likes and its tricks; difficulty makes it more patient,
## more accurate and better at reading the fight.

const ATTACKS := {
	"slashR": [[0.85, 0.8, 0.0, 0.45], [-0.85, -0.35, 0.2, 0.28]],
	"slashL": [[-0.85, 0.75, 0.0, 0.45], [0.85, -0.3, 0.2, 0.28]],
	"overhead": [[0.15, 1.0, 0.0, 0.5], [0.0, -0.55, 0.3, 0.3]],
	"thrust": [[0.05, 0.25, 0.0, 0.35], [0.0, 0.3, 1.0, 0.22]],
	"low": [[0.9, 0.1, 0.0, 0.4], [-0.8, -0.8, 0.2, 0.3]],
}
const ALL := ["slashR", "slashL", "overhead", "thrust", "low"]
## A giant's blows at a man far smaller than he is: every one ends on the man, at his height
## (Bot.aim_small; the heights here are off that). Not only the chop from above (user: the
## giants only ever strike top to bottom): a sweep round from either side through him, one low
## at his legs, a thrust of the head of the weapon into him. The chop is raised over the right
## shoulder and the thrust drawn back at the hip (raised straight up before him, or held at his
## chin, the haft and the hands stood in front of his face: user).
const GIANT := {
	"chop": [[0.8, 1.25, 0.0, 0.5], [0.0, 0.0, 0.3, 0.3]],
	"sweepR": [[1.0, 0.1, 0.0, 0.5], [-1.0, 0.0, 0.1, 0.36]],
	"sweepL": [[-1.0, 0.1, 0.0, 0.5], [1.0, 0.0, 0.1, 0.36]],
	"low": [[0.95, -0.2, 0.0, 0.45], [-0.95, -0.35, 0.1, 0.34]],
	"thrust": [[0.35, -0.05, 0.0, 0.4], [0.0, 0.1, 1.0, 0.26]],
}
const GIANT_ODDS := {"chop": 0.3, "sweepR": 0.22, "sweepL": 0.2, "low": 0.16, "thrust": 0.12}
const PERSONALITIES := {
	"standard": {"attacks": ALL},
	"turtle": {"attacks": ["thrust", "thrust", "low"], "think": 1.6, "approach": 0.5, "shield": true, "ideal": 0.75},
	"berserker": {"attacks": ["slashR", "slashL", "overhead"], "think": 0.15, "sprint": true, "power": true, "ideal": 0.6, "kick": 2.0},
	"coward": {"attacks": ALL, "keepAway": [3.5, 6.5], "ability": "rock", "cooldown": [1.8, 3.2]},
	"medic": {"attacks": ["thrust", "low"], "keepAway": [3.0, 5.0], "support": true, "ability": "heal", "cooldown": [5.0, 7.0]},
	"retiarius": {"attacks": ["thrust", "thrust", "low"], "ability": "net", "range": [2.2, 6.0], "cooldown": [7.0, 10.0]},
	"executioner": {"attacks": ["overhead"], "think": 1.3, "approach": 0.6, "power": true, "windup": 1.5},
	"praetorian": {"attacks": ["thrust", "slashR", "low"], "shield": true, "approach": 0.75, "think": 0.9, "ideal": 0.65},
	"hoplite": {"attacks": ["thrust", "thrust", "thrust", "low"], "shield": true, "approach": 0.7, "think": 0.9, "ideal": 1.05},
	"duelist": {"attacks": ["slashR", "slashL", "slashR", "slashL", "thrust"], "think": 0.5, "ideal": 0.75, "combo": 0.35, "dodge": 0.3},
	"bully": {"attacks": ["thrust", "thrust", "slashR"], "shield": true, "approach": 0.9, "think": 0.8, "ideal": 0.6, "kick": 2.0},
	"brute": {"attacks": ["overhead", "slashR", "slashL"], "power": true, "windup": 1.25, "think": 1.1, "kick": 3.0, "ideal": 0.85},
	"archer": {"attacks": ["thrust", "low"], "keepAway": [5.0, 9.0], "bow": true, "kick": 3.0},
	"skirmisher": {"attacks": ["thrust", "slashR", "slashL"], "ideal": 0.7, "think": 0.7},
	"pyro": {"attacks": ALL, "keepAway": [4.0, 7.5], "ability": "pot_fire", "range": [3.0, 9.0], "cooldown": [4.0, 6.0]},
	"whirler": {"attacks": ["slashR", "slashL", "overhead", "slashR"], "power": true, "ideal": 1.0, "think": 0.7},
}

## How a man fights with what he holds (user: the gladiators should know every weapon in the game
## and fight like real ones): the blows that weapon is made for (weights over ATTACKS), how far
## off he stands to it (of his reach), and how he keeps a man at its length. Read off the weapon
## itself (Bot.style_of), so one from the forge is fought with as its shape says.
const STYLES := {
	"sword": {"attacks": {"thrust": 3.0, "slashR": 2.0, "slashL": 2.0, "overhead": 1.0, "low": 1.5}, "ideal": 0.9},
	"short": {"attacks": {"thrust": 4.0, "slashR": 2.0, "slashL": 2.0, "low": 1.0}, "ideal": 0.7, "close_in": true},
	"spear": {"attacks": {"thrust": 7.0, "low": 1.5, "overhead": 0.5}, "ideal": 1.15, "keep_out": 0.75},
	"great": {"attacks": {"slashR": 3.0, "slashL": 3.0, "overhead": 2.0, "thrust": 2.0, "low": 1.0}, "ideal": 0.95},
	"axe": {"attacks": {"overhead": 3.5, "slashR": 2.5, "slashL": 2.5, "low": 1.5}, "ideal": 0.9},
	"blunt": {"attacks": {"overhead": 4.0, "slashR": 2.5, "slashL": 2.5, "low": 1.0}, "ideal": 0.85},
	"chain": {"attacks": {"overhead": 3.5, "slashR": 3.0, "slashL": 3.0}, "ideal": 1.1},
	"ranged": {"attacks": {"thrust": 1.0, "low": 1.0}, "ideal": 0.9},
	"fists": {"attacks": {"thrust": 1.0}, "ideal": 0.9},
}

## The style a weapon is fought in (STYLES): what shoots from range, swings on a chain, crushes,
## thrusts from a long haft, sweeps two-handed, chops with a blade to one side, or is short.
static func style_of(w) -> String:
	if w == null or not is_instance_valid(w):
		return "fists"
	var d: Dictionary = w.design
	if d.get("shoots"):
		return "ranged"
	if d.get("chain") is Dictionary:
		return "chain"
	var st: Dictionary = w.stats if w.stats is Dictionary and not w.stats.is_empty() else d.get("stats", {})
	var edge := int(st.get("edge", 0))
	var point := int(st.get("point", 0))
	if w.crusher() or (edge == 0 and point <= 2):
		return "blunt"
	if w.reach >= 1.0 and point >= 2 and edge <= 14 and point * 4 >= edge:
		return "spear"
	if w.reach >= 1.2 and edge >= 20:
		return "great"
	if w.edge_side() != 0.0 and edge <= 20:
		return "axe"
	if w.reach <= 0.55:
		return "short"
	return "sword"

var c: Fighter
var diff := 0.5
var skill := 0.5               # diff as a 0..1 craft (0.1 a raw novice, 0.95 and over a champion)
var style := "sword"
var style_w = null             # the weapon the style was read off
var threat_t := 0.0            # how long a blow has been coming at him
var threat_met := false        # this blow already answered (or let through)
var foe_fast := 0.0            # the other man's weapon at speed lately (s since)
var foe_was := 0.0             # its speed a step ago
var aim_bias := Vector2.ZERO   # a point held on the man: how far the hand mark is off, fed back (Bot._point_on)
var stab_at := ""              # the blow under way is a stab at his "chest", "head" or "legs" ("": a stroke)
## Hurt, a man grows wary (user): past WARY_FROM of his wound (Fighter.wound: blood lost, a bad
## trunk or leg) he keeps a longer distance, is slower to begin a blow, strings fewer together;
## and near the end of his blood he gathers himself for one desperate blow now and then, a lunge
## from further out with all his weight in it. A boss or a giant has half the wariness and all
## of the desperation; an enraged giant none of either.
## Where a blade is fought from, of its reach: stood off at SWEET_IDEAL, stepping in with a blow
## no further than SWEET_STOP, and giving ground in one under SWEET_IN.
const SWEET_IDEAL := 0.85
const SWEET_STOP := 0.85
const SWEET_IN := 0.72
const WARY_FROM := 0.4
const WARY_BOSS := 0.5
const DESPERATE_BLOOD := 25.0
var desperate_t := 3.0   # until the next desperate blow may come
var desperate := false   # the blow under way is the desperate one
var p: Dictionary
var state := "approach"
var hand := {"x": 0.1, "y": 0.2}
## A blade in each hand (dual()): the blow under way is struck with `att_side`, its hand's mark
## in `hand` (as if it were the right: mirrored for the left), and the other hand's mark is kept
## in `hand_rest`, up before him in guard. A run of blows goes from hand to hand.
var att_side := "R"
var hand_rest := {"x": 0.3, "y": 0.35}
var attack: Array = []
var key := 0
var key_t := 0.0
var aim_low := 0.0   # a big man's blow brought lower while its head is held above the small one
var feint_to: Array = []
var strafe := 1.0
var strafe_t := 0.0
var think := 0.0
var recover_t := 0.0
var dodge_t := 0.0
var dodge_cool := 0.0
var dodge := ""
var jab_cd := 0.0
# A short, committed counter under the arc of the weapon. Cooldown starts
# on release, long enough for the victim to stand, turn and move away.
const CLINCH_IN := 0.66
const CLINCH_DRAW := 0.48
const CLINCH_DRIVE := 0.22
const CLINCH_COOL := 3.6
var clinch_id := 0
var clinch_dir := Vector3.ZERO
var clinch_height := 0.0
var clinch_follow := 0.0
var clinch_stamped := false
var aim_pick = null
static var map_aware := true  # (the cover of a map and its chariot are gone round and kept out of: _round_the_cover)
static var open_on := true    # (a man with armour on him is struck where it is gone: open_regions)
static var tempo_on := true   # (the recovery of a blow follows the weight of what the arm holds: tempo_of)
var giant_kind := ""   # which of the GIANT blows is under way ("": a man's blow)
var boss_draw := 0.0          # duration fixed when a blow is announced, even across a phase change
var boss_contacts := 0        # the contact count at release, before the weapon moves through the target
var boss_mark := Vector3.ZERO
var boss_chain := 0
var boss_grab_t := 0.0
var boss_reaching := false
var boss_shove_t := 0.0
var boss_shove_after := 0.0
var titan_moves := []         # exhaust the five lines of attack before repeating them
var rng := RandomNumberGenerator.new()
var grab_cool := 4.0            # the first grab waits: the weapon comes first
var lodged_t := 0.0             # how long his blade has been stuck in the man he struck
var gave_up = null              # the weapon he let go of, stuck in a man: not gone back for at once
var gave_up_t := 0.0
var grab_reach := 0.0           # a grab under way: the hand reaching for him (s)
const GRAB_REACH := 1.0
const GRAB_DOWN_RATE := 0.35   # how often (per second, close by) he bends to pick up a man on the sand, empty-handed
const GRAB_DOWN_RATE_ARMED := 0.2   # and with a weapon in his other hand (the weapon is the main threat)
const FOE_DOWN_SPEAR := 1.55   # how far (of his size) a spear's reach is taken to be against a man down on the sand
const GRAB_DOWN_REACH := 2.6   # and how much longer he gets to reach him, bent over (he lets his hips down at a pace his legs hold: seconds, for a man on the sand)
var hold_t := 0.0
var hold_move := ""
var follow_t := 0.0
var hold_side := "L"            # the hand a man is held in (the hoist and throw follow it)
## A colossus (a giant bare-handed over men a third his size: Polyphemus, mods.colossus) has no weapon's
## blows: his are a fist hammered down from over his head ("crush"), the foot stamped down on a man
## ("stamp") or swept low through him ("punt": Fighter `kick` and `punt`), and the grab, the hoist and
## the throw (_wrestle). Each is shown in a wind-up the man can read and step out of.
const CRUSH_RAISE := 0.9        # the fist drawn up over his head before it comes down (s)
const CRUSH_HOLD := 0.5         # and how long he stands after it has come down (s)
const CRUSH_STAND := 0.36       # how near the man he stands for it (x S)
const COLOSSUS_CRUSH_FROM := 0.8  # how far off a man standing (x S) he begins a crush (stepping in to CRUSH_STAND as the fist goes up)
const COLOSSUS_PUNT_FROM := 0.72  # and a punt
const BOULDER_FROM := 1.1             # a man further off than this (x S) has a rock thrown at him
const BOULDER_RANGE := 16.0           # (m) and no further
const BOULDER_EVERY := Vector2(3.5, 6.0)
var boulder_t := 2.0
var cmove := ""                 # the colossus's move under way: "crush", "stamp" or "punt" ("": none)
var cmove_t := 0.0              # how long it has been under way (s)
var cmove_wind := 0.0           # when to release the advertised move
var cmove_fired := false        # the blow of the move sent (the fist let go, the knee's kick asked for)
var cmove_locked := false       # a crush laid on its mark: where the man was as the body went down, and no more
var cmove_at := Vector3.ZERO    # that mark
var cmove_side := "R"
var giant_disarmed := false
var rearm_time := 0.0
var pickup_started := -INF
var pickup_last := -INF
var pickup_retry := -INF
var ability_t := 1.0
var swat_t := 0.0               # how long he has been swatting at bees on him
var draw_t := -0.8
var panic_t := 0.0             # enraged: when the blind lurch changes
var air_t := 0.0               # enraged: the next swing at the air, whatever is in reach
var rage_goal := Vector3.ZERO  # enraged: where he thinks the man is (heard or felt, with error)
var rage_known := false
var panic_off := Vector3.ZERO  # where, off the man, the half-blind giant is facing now
var panic_mx := 0.0
var weave := 0.0               # the guard's own motion: the blade is never held dead still
var lunge := false             # this blow began out of reach: he steps in with it
var react := ""                # a hit reaction under way: "clutch" (hand to the wound), "flinch" (recoil), "stagger"
var react_t := 0.0
var react_cd := 0.0            # no reaction again before this has run down
var react_part := ""
var react_dir := 1.0           # which way the flinch sways
var limp_ph := 0.0             # the step a lame leg falters on

var tactical_side := "R"
var tactical_weak := {"R": false, "L": false, "legR": false, "legL": false, "body": false}
var tactical_clock := {"R": 0.0, "L": 0.0, "legR": 0.0, "legL": 0.0, "body": 0.0}
var tactical_warning := false
var tactical_mark = null
var tactical_target := 0
var tactical_opening := false
var tactical_heal: Fighter
var tactical_heal_t := 0.0
var tactical_hurt := 0
var tactical_heal_hurt := 0
var tactical_lanes_t := 0.0
var shield_wait := 0.0
var bow_back_until := 0.0
var ground_armed := false
var tactical_lane_goal = null
var tactical_roared := false
var tactical_roar_t := 0.0
var tactical_fury_t := 0.0

var came_armed := true   # whether he came into the fight with a weapon in a hand (set as his wits are made): only such a man takes up a loose thing of the arena's when he is empty-handed
func _init(fighter: Fighter, difficulty := 0.5, personality := "standard", seed_ := 0) -> void:
	c = fighter
	diff = difficulty
	skill = clampf((difficulty - 0.1) / 0.85, 0.0, 1.0)
	p = PERSONALITIES.get(personality, PERSONALITIES.standard)
	rng.seed = seed_ if seed_ else randi()
	strafe = -1.0 if rng.randf() < 0.5 else 1.0
	ability_t = 0.4 if p.has("range") else 1.0 + rng.randf() * 2.0
	fighter.hit_taken.connect(_on_hit)
	came_armed = fighter.weapons.get("R") != null or fighter.weapons.get("L") != null

## A man does not take every blow like a post: now and then he grabs the place that was hit, doubles
## up or jerks back from it. Seldom (a cooldown, and a chance that grows with the damage), short,
## and never so long that he stops fighting: the weapon hand keeps its own business throughout.
func _on_hit(_f: Fighter, info: Dictionary) -> void:
	if not info.get("blocked", false) and float(info.get("dmg", 0.0)) > 0.0:
		tactical_hurt += 1
	if react_cd > 0.0 or not c.alive or info.get("blocked", false) or c.state != "stand":
		return
	var dmg: float = float(info.get("dmg", 0.0))
	if dmg < 3.0:
		return
	var nerve := 0.35 if p.get("power", false) and p.get("sprint", false) else 0.9   # berserkers shrug it off
	if p.get("shield", false) or p.has("keepAway"):
		nerve = 1.2
	var hit_part := str(info.get("part_name", "torso"))
	var leg := hit_part.begins_with("thigh") or hit_part.begins_with("shin")
	var opened := not (info.get("removed", []) as Array).is_empty()
	# (A little likelier than it was, and a cut leg likelier still: user, NPCs only.)
	if rng.randf() > clampf(dmg / 24.0, 0.12, 0.75) * nerve * (1.15 - 0.4 * diff) * (1.5 if leg and opened else 1.0):
		return
	react_part = hit_part
	react_dir = -1.0 if rng.randf() < 0.5 else 1.0
	var big: bool = dmg > 16.0
	var free: bool = not c.weapons.L and not c.two_handed and c.hand_works("L")
	if leg and (opened or (dmg > 10.0 and rng.randf() < 0.6)):
		# Cut in the leg: down on that knee a moment, a hand to it.
		react = "kneel"
		react_t = rng.randf_range(0.7, 1.1) * (1.0 + 0.25 * minf(1.0, dmg / 24.0))
	elif big and rng.randf() < 0.5:
		react = "stagger"
		react_t = rng.randf_range(0.5, 0.8)
	elif free and rng.randf() < 0.75:
		# (A hand to the wound for a moment, not a pause in the fight: the bouts are short, and a
		# second and a half of it was a quarter of one.)
		react = "clutch"
		react_t = rng.randf_range(0.55, 0.95) * (1.0 + 0.25 * minf(1.0, dmg / 24.0))
	else:
		react = "flinch"
		react_t = rng.randf_range(0.35, 0.6)
	react_cd = react_t + rng.randf_range(3.5, 6.0)   # (a hard-hit man held a wound a fifth of the bout)

## Where the free hand goes to hold the wound (a mark in the mouse pane), by the part that was hit.
func _wound_mark(part: String) -> Dictionary:
	var S := c.S
	var tx := 0.0
	var y := 0.1
	if part == "head":
		y = 1.15
	elif part.begins_with("thigh") or part.begins_with("shin"):
		y = -1.2
		tx = (-0.18 if part.ends_with("L") else 0.18) * S
	elif part.begins_with("upperArm") or part.begins_with("forearm"):
		tx = float(c.shoulder["R" if part.ends_with("R") else "L"].x) * 0.8
		y = 0.35
	elif part != "torso":
		y = -0.1
	# Invert hand_target_local's x for the left hand: x = -hx * 0.5 * S - 0.1 * S.
	return {"x": clampf(-(tx + 0.1 * S) / (0.5 * S), -2.0, 2.0), "y": y, "tuck": 1.0}

## How long a man watches a blow come before he does anything about it (s): a skilled one soon, a novice late, and a ringing head later still (user: head damage changes how he works).
static func see_time(skill_: float, ringing: float) -> float:
	return 0.3 - 0.24 * skill_ + 0.3 * ringing

## The chance that he does something about it (before his personality's own): by his skill, less for a wound and for a ringing head.
static func dodge_chance(skill_: float, wound_: float, ringing: float) -> float:
	return (0.06 + 0.84 * skill_) * (1.0 - 0.6 * wound_) * (1.0 - 0.5 * ringing)

## Bends the input for the reaction under way (called last, so it rides over the plan).
## The reaction's clock, run every step whatever else he is doing (going for a weapon on the
## sand, wrestling): a reaction does not last longer for being out of the fight a moment.
func _react_clock(dt: float) -> void:
	react_cd = maxf(0.0, react_cd - dt)
	if react == "":
		return
	react_t -= dt
	if react_t <= 0.0 or c.state != "stand" or not c.alive:
		react = ""

func _react(_dt: float, inp: Dictionary) -> void:
	_hurt_limbs(_dt, inp)
	if react == "":
		return
	var swinging: bool = state == "attack"
	match react:
		"kneel":
			inp.crouch = true
			if not swinging:
				inp.mz = 0.0
				inp.mx = 0.0
			if not c.weapons.L and not c.two_handed and c.hand_works("L"):
				inp.off = _wound_mark(react_part)
		"clutch":
			if not c.weapons.L and not c.two_handed:
				inp.off = _wound_mark(react_part)
			if not swinging:
				inp.mz = minf(float(inp.mz), 0.0) if react_t > 0.35 else float(inp.mz)
				if react_part.begins_with("torso") or react_part == "belly":
					inp.crouch = true   # doubled over the belly
		"flinch":
			if not swinging:
				inp.mz = minf(float(inp.mz), -0.7)
				inp.mx = float(inp.mx) + react_dir * 0.4
			if c.weapons.L == null and not c.two_handed and react_part == "head":
				inp.off = _wound_mark("head")
		"stagger":
			if not swinging:
				inp.mz = -0.9
				inp.mx = react_dir * 0.6
				inp.crouch = true

## His body shows what was done to it (NPCs only: a player's limbs are his own to move): a ruined
## free arm hangs at his side instead of coming up into guard, and a leg badly hurt makes him
## falter on it, step by step.
func _hurt_limbs(dt: float, inp: Dictionary) -> void:
	if c is Beast or not c.alive or c.state != "stand":
		return
	if not c.weapons.L and not c.two_handed and not c.arm.L.fore.severed and react != "clutch" and c.arm_func("L") < 0.4:
		inp.off = {"x": clampf(-(float(c.shoulder.L.x) + 0.1 * c.S) / (0.5 * c.S), -2.0, 2.0), "y": -1.5, "tuck": 1.0}
	var lame := minf(c.leg_func("L"), c.leg_func("R"))
	if lame > 0.0 and lame < 0.6 and absf(float(inp.mz)) + absf(float(inp.mx)) > 0.1:
		limp_ph += dt * TAU * 1.6
		var k := lerpf(0.5 + 0.5 * absf(sin(limp_ph)), 1.0, lame / 0.6)
		inp.mz = float(inp.mz) * k
		inp.mx = float(inp.mx) * k

func _lerp_hand(x: float, y: float, k: float) -> void:
	k = minf(1.0, k)
	hand.x += (x - hand.x) * k
	hand.y += (y - hand.y) * k

const DUAL_MAX_S := 1.4   # (from this size up a man is a giant: his blows are his own)
var down_reach := -1.0   # a giant's: how far out from him his blow's head comes down on the sand (learnt from his blows at a man down)
var low_seen := INF       # (the lowest the head has come in the blow under way, and how far out it was then)
var low_h := 0.0
const DOWN_REACH_LEARN := 0.6
const GIANT_STAMP_S := 1.5     # a giant this big stamps on a man down under his foot, between his blows
const GIANT_STAMP_RATE := 1.6  # how often (per second, a man under the foot) he does
const GIANT_SHOVE_IN := 0.55   # a man nearer a giant than this (x S), on his feet, is shoved off (he is under the swing)
const GIANT_SHOVE_RATE := 0.6  # (per second; a giant big enough to pick a man up reaches for him as well, GRAB_CLOSE_RATE)
const GRAB_CLOSE_RATE := 0.9
const GIANT_GRAB_S := 1.8
const RUN_DOWN_GAP := 1.0      # a man this far (x S) past a giant's blow, not coming in, is run down at a stride
const GIANT_CLOSE_KICK_RATE := 0.8
const GRAB_STOOP_IN := 0.6     # a man nearer than this (x S) is reached for down where he is (grabAt), not out at the giant's shoulder
const HOLD_SLAM_BARE := 0.75   # a bare-handed giant's share of slams among his grabs (the rest thrown)

## A weapon in each hand (no shield, not both hands on one haft) and the left arm good for it:
## he fights with both.
func dual() -> bool:
	var l = c.weapons.L
	return c.weapons.R != null and l != null and is_instance_valid(l) and not l.is_shield and not c.two_handed and c.hand_works("L") and c.S < DUAL_MAX_S

## The blow goes to the other hand (two blades): the hand that struck comes up into guard.
func _swap_hands() -> void:
	var h := hand
	hand = hand_rest
	hand_rest = h
	att_side = "L" if att_side == "R" else "R"

## Two blades: the hand whose turn it is strikes (its mark mirrored onto the left arm when it is
## the left), the other is held up before him, its point at the man; between blows the left one
## is a second guard beside the right.
func _dual_hands(inp: Dictionary, gy: float, dt: float) -> void:
	var k := minf(1.0, dt * 6.0)
	hand_rest.x += (0.3 - float(hand_rest.x)) * k
	hand_rest.y += (clampf(gy + 0.15, 0.0, 0.9) - float(hand_rest.y)) * k
	if att_side == "L":
		inp.off = {"x": -float(hand.x), "y": float(hand.y)}
		inp.offThrust = float(inp.get("thrust", 0.0))
		inp.offTwist = -float(inp.get("twist", 0.0))
		inp.thrust = 0.0
		inp.twist = 0.0
		inp.main = hand_rest.duplicate()
	else:
		inp.off = {"x": -float(hand_rest.x), "y": float(hand_rest.y)}

## The hand mark that lays the point of `w` on `at` (a stab; a couched spear on guard): the line
## asked for, corrected a little each step by where the point really lies (a haft in two hands
## pitches up or down twice as far as its mark asks, more on the move: spearaim.gd; the bots'
## spears were held over the other man's head and every stab went past him). `hold`: the
## correction kept as it is (the stab being driven out along its line).
func _point_on(w: Weapon, at: Vector3, dt: float, hold := false, down := false) -> Vector2:
	var want := at - w.grip_world()
	var now: Vector3 = PD.quat_of(w) * Vector3.UP
	var flat := Vector2(want.x, want.z).length()
	# (Turning to him, or he is in past the point: the line asked for is held near the level and
	# straight ahead, and what it is off by is not learnt from it.)
	var dyaw := clampf(wrapf(atan2(want.x, want.z) - c.yaw, -PI, PI), -0.6, 0.6)
	var now_yaw := wrapf(atan2(now.x, now.z) - c.yaw, -PI, PI)
	var spear := Fighter.is_spear(w)
	var pitch := clampf(atan2(want.y, maxf(flat, 0.3)), -0.7, 0.6)
	if spear and flat < 1.1:
		pitch = clampf(pitch, -0.9 if down else -0.25, 0.25)   # (he is in past the point: the haft is kept level at him, not stood on end; a man on the sand is stabbed from above)
	var now_pitch := atan2(now.y, Vector2(now.x, now.z).length())
	var ky := 0.85 if spear else PI / 2.0 / 1.6   # the pitch a unit of the mark gives
	var kx := 0.6 if spear else PI / 4.0          # and the turn aside
	if not hold and flat > 0.6 and absf(dyaw) < 0.45:
		aim_bias.y = clampf(aim_bias.y + (pitch - now_pitch) / ky * 1.5 * dt, -0.35, 0.35)
		if not spear:   # (a spear is turned true by the fighter himself: Fighter._spear_trued)
			aim_bias.x = clampf(aim_bias.x - (dyaw - now_yaw) / kx * 1.0 * dt, -0.3, 0.3)
	return Vector2(clampf(-dyaw / kx + aim_bias.x, -0.9, 0.9), clampf(pitch / ky + aim_bias.y, -1.1, 1.0))

## Where a man is open (the owner's pick for the bots: aim by armour and by what has fallen off it): the regions of his body, "head", "chest" (his trunk) and "legs" (thighs and shins), that his armour covers
## least, a part counting as bare for the share of the plates it was made of that are gone (a part he never armoured is bare, as it is), a region for the mean of its parts. Those within OPEN_NEAR of the barest,
## when that is at least OPEN_MIN bare and OPEN_MARGIN barer than his best covered; [] when he wears no armour anywhere or is as open everywhere (nothing to choose by).
const OPEN_MARGIN := 0.25
const OPEN_MIN := 0.5
const OPEN_NEAR := 0.15
const REGIONS := {"head": ["head"], "chest": ["torso"], "legs": ["thighL", "thighR", "shinL", "shinR"]}
static func open_regions(target) -> Array:
	if target == null or not is_instance_valid(target) or target.get("by_name") == null or not target.has_method("armor_cells"):
		return []
	var bare := {}
	var worn := 0
	for r in REGIONS:
		var tot := 0.0
		for n in REGIONS[r]:
			var cells: Dictionary = target.armor_cells([n])
			worn += int(cells.on)
			tot += 1.0 if int(cells.all) == 0 else 1.0 - float(cells.on) / float(cells.all)
		bare[r] = tot / float((REGIONS[r] as Array).size())
	if worn == 0:
		return []
	var best := 0.0
	var worst := 1.0
	for r in bare:
		best = maxf(best, float(bare[r]))
		worst = minf(worst, float(bare[r]))
	if best < OPEN_MIN or best - worst < OPEN_MARGIN:
		return []
	var out := []
	for r in REGIONS:
		if float(bare[r]) >= best - OPEN_NEAR:
			out.append(r)
	return out

## How much longer than it was a man takes to be ready to strike again with what he holds: the arm's share of it (Fighter.carry_share: 1 while the weapon asks no more than the arm carries, less as it asks more)
## taken as the time of the blow's recovery, so that a weak man's heavy weapon is back a little later than a strong man's (and a light blade's as it was). At most 2.2 times.
static func tempo_of(share: float) -> float:
	return 1.0 / maxf(0.45, share)

## The height the end of the next blow is aimed at (`aim_pick`: null leaves it to the stroke) and where a stab goes (`stab_at`), picked as an attack begins: where the man's armour is gone, if he wears any and
## the bot has the craft to see it (open_regions); else, for a man who can fight, now his head and now low, as it always was. (A giant's blows are brought down onto the man himself: aim_small.)
func _aim_for(target: Node3D, me: Vector3, big: bool) -> void:
	aim_pick = null
	var S_: float = maxf(0.1, float(c.S))
	var open := ""
	if open_on and not big and target is Fighter:
		var regions := open_regions(target)   # (asked before any die is thrown: a man with no armour on him costs the bot's dice nothing)
		if not regions.is_empty() and rng.randf() < clampf((skill - 0.3) * 1.3, 0.0, 0.9):
			open = regions[rng.randi_range(0, regions.size() - 1)]
	if open != "":
		var head_y0: float = minf(1.0, (target.head.global_position.y - me.y) / S_ * 0.9)
		aim_pick = head_y0 if open == "head" else (-0.6 if open == "legs" else clampf((target.torso.global_position.y - me.y) / S_ * 0.9, -0.4, 0.5))
		if stab_at == "chest" and open != "chest":
			stab_at = open
	elif diff > 0.45 and not big and rng.randf() < (diff - 0.35) * 1.2:
		var head_y: float = minf(1.0, (target.head.global_position.y - me.y) / S_ * 0.9)
		aim_pick = head_y if rng.randf() < 0.6 else -0.6
		if stab_at == "chest" and float(aim_pick) > 0.0:
			stab_at = "head"

## Where on a man a stab goes: his chest, his face, or a thigh (on the sand, wherever he lies).
static func stab_mark(target: Node3D, where: String) -> Vector3:
	var tS: float = float(target.get("S")) if target.get("S") != null else 1.0
	var tp: Vector3 = target.torso.global_position
	var down: bool = target.get("state") != null and target.state != "stand"
	if where == "head" and target.get("head") != null and is_instance_valid(target.head) and not down:
		return target.head.global_position
	if where == "legs" and not down:
		return Vector3(tp.x, tp.y - 0.42 * tS, tp.z)
	return tp + Vector3(0, 0 if down else 0.1 * tS, 0)

## A stab or a stroke for the blow just picked (Bot.stab_at): a thrust goes at his chest, or his
## face when the bot picked that; with a spear every blow is a stab, low at a thigh, high at the
## face.
func _stab_for(blow: Array) -> Array:
	stab_at = "chest" if blow == ATTACKS.thrust else ""
	if style == "spear":
		stab_at = "legs" if blow == ATTACKS.low else ("head" if blow == ATTACKS.overhead else "chest")
		return ATTACKS.thrust
	return blow

func _pick(list: Array) -> Array:
	giant_kind = ""
	return ATTACKS[list[rng.randi_range(0, list.size() - 1)]]

## How far the other man's weapon reaches from him (his arm and his blade, as Bot.update's reach).
static func tw_reach(target: Node3D) -> float:
	var tS: float = float(target.get("S")) if target.get("S") != null else 1.0
	var ws = target.get("weapons")
	var tw = ws.get("R") if ws is Dictionary else null
	return 0.55 * tS + (float(tw.reach) if tw != null and is_instance_valid(tw) else 0.25) * 0.85

## The next blow: the ones his weapon is made for, his own ways on top (an executioner chops, a
## hoplite stabs whatever he holds).
func _pick_styled() -> Array:
	giant_kind = ""
	var weights: Dictionary = (STYLES.get(style, STYLES.sword).attacks as Dictionary).duplicate()
	var own: Array = p.get("attacks", ALL)
	if own != ALL:
		for k in weights:
			weights[k] = float(weights[k]) * 0.35
		for k in own:
			weights[k] = float(weights.get(k, 0.0)) + 2.0
	var tot := 0.0
	for k in weights:
		tot += float(weights[k])
	if tot <= 0.0:
		return _pick(own)
	var r := rng.randf() * tot
	for k in weights:
		r -= float(weights[k])
		if r <= 0.0:
			return ATTACKS[k]
	return ATTACKS[weights.keys()[0]]

## A giant's next blow (GIANT): an executioner chops more often, a berserker sweeps.
func _giant_pick() -> Array:
	if c.boss_phase > 0 and c.boss_key == "titan":
		if titan_moves.is_empty():
			titan_moves = GIANT.keys()
		var i := rng.randi_range(0, titan_moves.size() - 1)
		if titan_moves[i] == giant_kind:
			i = (i + 1) % titan_moves.size()
		giant_kind = titan_moves.pop_at(i)
		return GIANT[giant_kind]
	var odds: Dictionary = GIANT_ODDS.duplicate()
	if p.get("attacks", []) == ["overhead"]:
		odds.chop = 0.45
	elif p.get("sprint", false):
		odds.sweepR = 0.3
		odds.sweepL = 0.3
	var tot := 0.0
	for k in odds:
		tot += float(odds[k])
	var r := rng.randf() * tot
	for k in odds:
		r -= float(odds[k])
		if r <= 0.0:
			giant_kind = k
			return GIANT[k]
	giant_kind = "chop"
	return GIANT.chop

## An opening is a real pause at the end of a missed blow. Both hands stay
## low and the boss stays put so a step aside buys time to close the gap.
func _boss_rest(dt: float, inp: Dictionary) -> Dictionary:
	_lerp_hand(0.55, -0.7, dt * 4.0)
	inp.main = hand.duplicate()
	inp.off = {"x": -0.55, "y": -0.65}
	return inp

func _boss_missed() -> void:
	var seconds := 0.8
	if c.boss_key == "talos":
		seconds = 1.2
	elif c.boss_key == "giant":
		seconds = 1.60 if c.campaign_boss_trial else 1.45
	c.boss_open(seconds + (0.2 if c.boss_phase == 3 else 0.0))

func _boss_draw_time(normal: float) -> float:
	var pace := 1.14 if c.boss_key == "minotaur" else 1.0
	if c.boss_phase == 3:
		pace *= 0.82
	return maxf(0.52 if c.S >= GIANT_STAMP_S else 0.36, normal * pace)

## One stroke to learn at first. Later a hit or a block lets the boss
## follow through from another angle. A miss always ends the series.
func _boss_follow(big: bool) -> Array:
	if not big:
		return _stab_for(ATTACKS.slashL if attack != ATTACKS.slashL else ATTACKS.thrust)
	match c.boss_key:
		"titan":
			return _giant_pick()
		"minotaur":
			giant_kind = "sweepL" if giant_kind != "sweepL" else "sweepR"
		"talos":
			giant_kind = "chop" if giant_kind != "chop" else "low"
		_:
			giant_kind = "thrust" if giant_kind != "thrust" else "sweepR"
	return GIANT[giant_kind]

## The input for this step against `target` (a Fighter or a Beast).
## `world`: {"loose": weapons lying about}.
func wariness() -> float:
	var w := clampf((c.wound() - WARY_FROM) / 0.4, 0.0, 1.0)
	return w * (WARY_BOSS if c.boss or c.S >= 1.5 else 1.0)

func _can_fight_grounded() -> bool:
	return c.state == "down" and c.S < GIANT_STAMP_S \
			and c.fights_down() and c.net_timer <= 0.0 and c.dying <= 0.0 and not is_instance_valid(c.grabbed_by) \
			and c.holding == null and not c._beast_has_me() and c.held_item == null

func update(dt0: float, target: Fighter, world := {}) -> Dictionary:
	if not world.has("tactics"):
		return _fight_inputs(dt0, target, world)
	ground_armed = world.get("coordinated", true) and world.get("adjusts_injury", true) and _can_fight_grounded()
	if world.get("adjusts_injury", true):
		_tactical_injury(dt0)
	tactical_fury_t = maxf(0.0, tactical_fury_t - dt0)
	var inp := _fight_inputs(dt0, target, world)
	# Crawling owns the arms. Plant them for a committed stroke, then let the
	# usual movement orders take over. Never pin the body or force a contact.
	if ground_armed and target != null and state == "attack" and inp.get("power", false):
		var held := _tactical_weapon(att_side)
		if held != null and not Fighter.is_bow(held) and held.stuck == null:
			inp.mx = 0.0
			inp.mz = 0.0
	if world.get("coordinated", true) and p.get("bow", false):
		inp.tactical_bow = target
	if c.state == "stand" and c.can_stand() and tactical_leg_hurt():
		inp.sprint = false
	if target != null and state != "attack" and recover_t <= 0.0 and dodge_t <= 0.0 and react_t <= 0.0 and c.state == "stand" \
			and not inp.has("faceAt") and not inp.get("power", false) and not inp.get("kick", false) and not inp.get("shove", false) \
			and not inp.get("jabR", false) and not inp.get("jabL", false):
		var side := _tactical_guard_side()
		if side != 0.0:
			var from := c.torso.global_position
			var toward: Vector3 = target.torso.global_position - from
			inp.faceAt = from + toward.rotated(Vector3.UP, side * deg_to_rad(20.0))
	return inp

func _fight_inputs(dt0: float, target: Fighter, world: Dictionary) -> Dictionary:
	# (A wound slows a man's thinking through wariness, below, not his whole clock: scaling dt by
	# the wound slowed his very blows, and left a hurt giant swinging in slow motion.)
	var dt := dt0
	# Enraged (a giant hurt in the head): no pause between blows, short wind-ups, wild wide
	# strokes one after another, the button always down, kicks and grabs far more often.
	var rage := c.enraged
	var wary: float = 0.0 if rage else wariness()
	var inp := {"mx": 0.0, "mz": 0.0, "main": hand.duplicate(), "off": {"x": -0.35, "y": 0.15}, "thrust": 0.0, "power": false, "twist": 0.0}
	_react_clock(dt0)
	if not c.alive:
		return inp
	var boss := c.boss_phase > 0
	var tactical := world.has("tactics")
	var coordinated: bool = tactical and world.get("coordinated", true)
	var adjusts_injury: bool = tactical and world.get("adjusts_injury", true)
	if boss:
		# A staggered or distracted boss must wind up again on resuming.
		if target == null or c.swarmed > 0.0 or c.bee_timer > 0.0 or c.state == "rising" or c.boss_open_t > 0.0:
			clinch_follow = 0.0
			clinch_stamped = false
			if boss_draw > 0.0 or cmove != "" or boss_reaching or boss_shove_t > 0.0:
				state = "guard"
				boss_draw = 0.0
				cmove = ""
				grab_reach = 0.0
				boss_reaching = false
				boss_shove_t = 0.0
				c.boss_warn("", 0.0)
		if c.boss_open_t > 0.0:
			return _boss_rest(dt, inp)
		if c.boss_warn_kind == "gaze" or (c.boss_key == "medusa" and c.has_meta("gaze_held")) or c.state == "rising":
			return inp
	# Covered in bees (a honey pot's swarm, a mystery amphora's): he swats at them, his blade and his
	# free hand swung about his head this way and that, backing off (what goes through a bee kills
	# it: Throwables).
	if float(c.swarmed) > 0.0 or float(c.bee_timer) > 0.0:
		swat_t += dt
		inp.main = {"x": sin(swat_t * 7.0) * 0.9, "y": 0.85 + cos(swat_t * 5.3) * 0.55}
		inp.off = {"x": -0.45 + sin(swat_t * 9.0 + 1.0) * 0.45, "y": 1.0 + cos(swat_t * 6.1) * 0.35}
		inp.power = true
		inp.mz = -0.35
		inp.mx = sin(swat_t * 1.3) * 0.4
		_react(dt0, inp)
		return inp
	swat_t = 0.0
	ability_t -= dt
	# (Counted in time, whatever he is doing: counted only while he circled, a man near the end
	# of his blood who kept on swinging waited twice as long for his desperate blow.)
	desperate_t -= dt
	# Medicus: walk to the most hurt ally and patch him up.
	if p.get("support", false) and coordinated:
		if _tactical_medic(dt, world, inp):
			return inp
	elif p.get("support", false):
		var hurt = null
		for a in world.get("allies", []):
			if a != c and a.alive and a.blood < 80.0 and (hurt == null or a.blood < hurt.blood):
				hurt = a
		if hurt:
			var hd := Vector2(hurt.torso.global_position.x - c.torso.global_position.x, hurt.torso.global_position.z - c.torso.global_position.z).length()
			inp.faceAt = hurt.torso.global_position
			inp.mz = 1.0 if hd > 1.1 else 0.0
			inp.sprint = hd > 4.0
			if hd < 1.4 and ability_t <= 0.0:
				inp.ability = {"type": "heal", "target": hurt}
				ability_t = rng.randf_range(p.cooldown[0], p.cooldown[1])
			return inp
	if target == null:
		if tactical and state == "attack" and key == 0:
			_tactical_cancel()
		return inp
	if tactical and state == "attack" and key == 0 and tactical_target != target.get_instance_id():
		_tactical_cancel()
	# His blade stuck in a man: he hauls on it, stepping back with the arm drawn in (the man comes
	# with it until it tears out), and lets go of it if it will not come.
	gave_up_t = maxf(0.0, gave_up_t - dt)
	var ls := c.lodged_side()
	if ls != "":
		if boss_shove_t > 0.0 or clinch_follow > 0.0:
			_cancel_counter()
		if boss_draw > 0.0:
			boss_draw = 0.0
			state = "guard"
			c.boss_warn("", 0.0)
		lodged_t += dt
		inp.faceAt = target.torso.global_position
		inp.mz = -0.8
		if ls == "R":
			inp.main = {"x": 0.0, "y": -0.9}
		else:
			inp.off = {"x": 0.0, "y": -0.9}
		if lodged_t > 1.6 + rng.randf() * 0.8:
			gave_up = c.weapons[ls] if c.weapons[ls] else c.reaching(ls)
			gave_up_t = 6.0
			inp.grab = true
			lodged_t = 0.0
		_react(dt0, inp)
		return inp
	lodged_t = 0.0
	if c.S >= GIANT_STAMP_S:
		_giant_weapon_state(target, adjusts_injury)
	if giant_disarmed and boss and c.boss_warn_t > 0.0 and cmove == "" and not boss_reaching:
		return inp   # another announced action still owns the warning
	if not giant_disarmed and tactical and _tactical_pause(dt, target, world, inp):
		return inp
	var special = _wrestle(dt, target, world, inp)
	if special != null:
		return special
	if giant_disarmed:
		_disarmed_orders(dt, target, world, inp)
		return inp
	if state != "attack":
		desperate = false
		if att_side != (tactical_side if tactical else "R"):
			_swap_hands()   # (out of a left-hand blow by whatever way: the right leads again)
	strafe_t -= dt
	if strafe_t <= 0.0:
		strafe = -strafe
		strafe_t = 1.5 + rng.randf() * 2.5
	var me := c.torso.global_position
	var tp: Vector3 = target.torso.global_position
	var dist := Vector2(tp.x - me.x, tp.z - me.z).length()
	var S := c.S
	# A weapon broken down to a stump is thrown aside, and he fights on with his fists (a giant:
	# his fists and his grip) or takes up another (user: the giant whose hammer broke stood there
	# and did nothing, measuring his stand-off by the whole hammer and swinging the haft at air).
	if c.weapons.R and c.weapons.R.is_stub() and c.state == "stand" and not c.fixed_hand.R:
		var stub: Weapon = c.release("R")
		if stub:
			gave_up = stub
			gave_up_t = 999.0
	var w: Weapon = _tactical_weapon(tactical_side) if adjusts_injury else c.weapons.R
	if boss_draw > 0.0 and not w:
		state = "guard"
		boss_draw = 0.0
		c.boss_warn("", 0.0)
	# (A weapon freed since the style was read off it, a spear thrown and swept off the sand, compares equal to the empty hand: `w != style_w` was false for a man with nothing in it,
	# the spear's style stayed and `w.reach` of the next line was read off nothing: the game crashed in the forge's backdrop fight, user. So the weapon is asked after by its life.)
	var style_gone: bool = typeof(style_w) == TYPE_OBJECT and not is_instance_valid(style_w)
	if style_gone or w != style_w:
		style_w = w
		style = style_of(w)
		aim_bias = Vector2.ZERO
	var tS := target.S
	# (The other man down on the sand, alive: the blows are brought down on him, and the spear's point at a slant, from nearer than its length.)
	var foe_down := target.state != "stand"
	var reach := 0.55 * S + (w.reach if w else 0.25) * 0.85
	# A map's chariot on its track (Hazards.chariot_flee): out of its way, across its line, running, looking where he goes.
	if map_aware and c.state == "stand" and String(world.get("map", "")) != "":
		var hz = world.get("hazards")
		if hz != null and is_instance_valid(hz):
			var flee: Vector3 = hz.danger_flee(me)
			if flee != Vector3.ZERO:
				inp.faceAt = me + flee * 4.0
				inp.mz = 1.0
				inp.sprint = true
				return inp
	if style == "spear" and w != null:
		reach = 0.7 * S + w.reach * 0.95   # (couched out in front, its point further off than a blade held up)
		if foe_down and S <= tS * 1.5:
			reach = minf(reach, FOE_DOWN_SPEAR * S)   # (held off at the whole length of the shaft, its point passed over a man lying on the sand: three hits in fifteen seconds, user)
	# Stood off where the blade meets him with its outer part, the fast one (user: every blow as
	# much momentum as the weapon can give): a man who presses in to a hand's breadth (the shield
	# men, the berserker) struck with the inner half of his blade at a walk's speed, and two of
	# them clinched like wrestlers. A short blade is fought close all the same.
	var weapon_style: Dictionary = STYLES.get(style, STYLES.sword)
	var ideal_k := float(p.get("ideal", weapon_style.ideal))
	if w != null and style != "short" and style != "fists":
		ideal_k = maxf(ideal_k, SWEET_IDEAL)
	var ideal := reach * ideal_k * (1.0 + 0.3 * wary)
	# A giant over a man a third his size: he steps in so the blade's length is over the man,
	# and every blow is brought down to where the man actually is (standing, or on the sand),
	# not swung at a giant's own height over his head.
	var big: bool = S > tS * 1.5 and w != null
	var inside_point := style == "spear" and dist < reach * 0.7 and not rage and not big
	# Bare-handed over a man that size, his fists go down at the man himself (`jabAt`, below).
	var over_small: bool = S > tS * 1.5 and w == null and c.held_item == null
	var colossal: bool = over_small and bool(c.mods.get("colossus", false)) and c.state == "stand" and c.can_stand()   # (down, or crawling on a leg gone, he fights with his fists as any bare-handed man does)
	var aim_small = null
	var swing_reach := reach
	if big:
		# Where the blade must end: on the man, a little below his chest. From the shoulder's
		# height that fixes the blade's pitch, and the pitch fixes how far off he must stand for
		# the blade's length to come down through him.
		# (Measured: at the end of a chop the hand is 0.27 S below the chest and 0.59 S ahead of
		# it; from there the blade's length must span to the man.)
		var low_y: float = tp.y - 0.2 * tS
		var hand_y: float = me.y - 0.27 * S
		var hand_fwd: float = 0.59 * S
		var dy := low_y - hand_y
		var horiz := sqrt(maxf(0.0, w.reach * w.reach - dy * dy))
		swing_reach = hand_fwd + horiz * 1.0
		# (Over a man on the sand the blade's length is all straight down, and the stand-off
		# came to the very length he swings from: he stopped a step outside it and stood by the
		# man for twenty seconds without a blow. He comes in inside it.)
		ideal = minf(hand_fwd + horiz * 0.65, swing_reach - 0.35)
		aim_small = clampf(atan2(dy, maxf(0.3, dist - hand_fwd)) / 0.92, -1.5, 0.6)
		# Over a man down on the sand his blow comes down flat along it, the head far out ahead of him: he stands
		# where his last blows brought the head down (down_reach, learnt from them), not on the man's knees (the
		# Cyclops stood a metre off a man lying there, his hammer coming down two metres past him: the owner's #137).
		if foe_down:
			if down_reach < 0.0:
				down_reach = hand_fwd + w.reach * 0.9
			ideal = down_reach
			swing_reach = down_reach + 0.4
	var keep_away = p.get("keepAway")
	if keep_away != null and p.get("bow", false) and ((tactical and w == null) or (w != null and str(w.design.get("shoots", "")) == "arrow" and not c.bow_hands_ok())):
		keep_away = null   # (an archer who can no longer draw his bow, an arm broken or gone, comes in and fights: Fighter.bow_hands_ok)
	var cornered: bool = keep_away != null and dist < 1.6
	if keep_away != null and not cornered:
		if dist < keep_away[0]:
			inp.mz = -1.0
		elif dist > keep_away[1]:
			inp.mz = 0.8
		inp.mx = strafe * 0.8
	else:
		var closing := state == "attack" or think <= 0.15
		if dist > ideal + (0.15 if closing else 0.6):
			inp.mz = minf(1.0, float(p.get("approach", 0.8)) * (1.0 if closing else 0.6))
		elif dist < ideal - (0.3 if w == null or style == "short" else 0.15):
			inp.mz = -0.7
		# He circles only once he is near: coming in from further off he walks straight at the man
		# (drifting aside as he came, he opened every bout with a walk off to one side, always the
		# same one, and only then came on to fight: user).
		inp.mx = strafe * (0.6 if dist < reach * 1.8 else 0.0) * (0.5 if p.get("shield", false) else 1.0)
		inp.sprint = dist > 2.5 if p.get("sprint", false) else dist > 6.0
		# A man who backs away before a giant at the giant's own walk, a step outside his blow, is run down: he strides out after
		# him (a spearman backing off kept a Titan at 4.8 m for thirty seconds, the two of them walking, the owner's #137).
		var run_from: float = swing_reach if big else (COLOSSUS_CRUSH_FROM * S if colossal else INF)
		if state != "attack" and c.state == "stand" and dist > run_from and dist < run_from + RUN_DOWN_GAP * S:
			var away_v: Vector3 = target.torso.linear_velocity - c.torso.linear_velocity
			var to_t: Vector3 = tp - me
			to_t.y = 0.0
			if away_v.dot(to_t.normalized()) > -0.3:
				inp.mz = 1.0
				inp.sprint = c.stamina > 30.0
		# A short blade is fought inside the other man's reach, where a long one has no room to
		# swing: past the end of his weapon in one rush, then kept there.
		if weapon_style.get("close_in", false) and dist > reach * 0.8 and c.state == "stand":
			var foe_reach := tw_reach(target)
			if foe_reach > reach * 1.2 and dist < foe_reach + 1.6:
				inp.mz = 1.0
				inp.sprint = skill > 0.3
		if recover_t > 0.0:
			recover_t -= dt
			inp.mz = -0.6
			inp.mx = strafe * 0.8
		if tactical_fury_t > 0.0 and not foe_down and dist > ideal:
			inp.mz = maxf(0.85, float(inp.mz))
		# A long haft is fought at its point: a man come in past it is backed away from, briskly
		# (a spear lost every bout to a short sword, fighting at the sword's length: duel.gd).
		# (Not a giant over a small man: where he stands is his blow's own length, `ideal` above.
		# Kept out at a giant's reach, he backed away from a man lying six metres off, stepped in
		# again, and stood there twenty seconds.)
		var keep_out: float = float(weapon_style.get("keep_out", 0.0))
		if keep_out > 0.0 and not big and state != "attack" and dist < reach * keep_out and c.state == "stand":
			inp.mz = -1.0
			inp.mx = strafe * 0.3
			inp.sprint = skill > 0.35 and dist < reach * keep_out * 0.85
	# Ranged trick almost ready but too close: back off to throwing range.
	if p.has("range") and ability_t < 0.8 and dist < p.range[0] + 0.6:
		inp.mz = -1.0
		inp.sprint = true
	if c.state != "stand":
		# Down and alive he does not lie there: he crawls at the man and fights on from the
		# sand (a giant with a leg blown off by a thunder pot lay still and the bout ran out
		# on him: user). Up to the man's reach, then he stays and swings.
		inp.mx = 0.0
		inp.mz = 1.0 if dist > reach * 0.6 + 0.3 * S else 0.0
		inp.faceAt = tp
		# (Down for good he turns on the sand with his head to the man: Fighter._lie_to_face.)
		inp.lieFace = c.fights_down()
		# Two leg wounds can leave both fighters crawling inside the point
		# forever. Back out only as far as the thrust gate below requires.
		if inside_point and not desperate and state != "attack" and target.fights_down() \
				and (ground_armed if world.has("tactics") else _can_fight_grounded()):
			inp.mz = -1.0
	# Ranged tricks: a rock, a net, a pot of Greek fire.
	if p.has("ability") and p.ability != "heal" and ability_t <= 0.0 and c.state == "stand" and (not tactical or c.hand_works("R")):
		var rg: Array = p.get("range", [2.5, 9.0])
		if dist > rg[0] and dist < rg[1]:
			inp.ability = {"type": p.ability, "target": target}
			ability_t = rng.randf_range(p.cooldown[0], p.cooldown[1])
	var gy := clampf((tp.y + 0.3 - me.y) / S * 0.9, -0.2, 0.8)
	# Empty-handed he boxes: both fists up before the chin. (Not a giant over a little man: up
	# before a giant's chin they were a man's height over the man's head.)
	if not c.weapons.R and c.held_item == null and not over_small:
		gy = maxf(gy, 0.95)
		if not c.weapons.L:
			inp.off = {"x": -0.2, "y": 1.05}
	# A shield on the arm is held up before him, whoever he is (only the shield-men did).
	if p.get("shield", false) or (c.weapons.L and c.weapons.L.is_shield):
		inp.off = {"x": -0.28, "y": gy}
	# A weapon flying at us: good bots dodge or parry.
	var tw = target.weapons.get("R")
	var tw_sp := 0.0
	var incoming := 0.0
	# (A giant does not shy from a small man's blade beyond that man's own reach, nor from one
	# flailing on the sand: measured by his own reach, every wave of a downed man's sword five
	# metres off sent him a step back, and he stood off him for twenty seconds.)
	if tw:
		var v: Vector3 = tw.linear_velocity
		tw_sp = v.length()
		# Even a colossus tracks recovery, though he never parries or dodges.
		if tw_sp > 4.5 - diff * 1.2 and not colossal and not (big and foe_down):
			var d: Vector3 = me - tw.global_position
			var near_r: float = (tw.reach + 0.8 * tS) * 1.2 if big else reach * (1.1 + 0.4 * diff)
			if d.length() < near_r and v.x * d.x + v.z * d.z > 0.0:
				incoming = tw_sp
	dodge_t = maxf(0.0, dodge_t - dt)
	dodge_cool = maxf(0.0, dodge_cool - dt)
	# The other man's blow: how long it has been coming, and his weapon slowing after a stroke
	# (he is open while he recovers it).
	if foe_was > 6.0 and tw_sp < foe_was * 0.6:
		foe_fast = 0.0   # (a stroke just spent)
	else:
		foe_fast += dt
	foe_was = tw_sp
	if incoming > 0.0:
		threat_t += dt
	else:
		threat_t = 0.0
		threat_met = false
	# Defence (user: fight like a real gladiator): seeing a blow come, a skilled man puts his shield
	# in its way, meets it with his own blade or steps out of its reach; a poor one sees it late
	# and seldom does anything about it. A master breaks off his own stroke to do it.
	if incoming > 0.0 and not threat_met and threat_t >= see_time(skill, c.ringing()) and not rage and c.state == "stand" and dodge_cool <= 0.0 and (state != "attack" or (skill > 0.75 and key == 0 and not boss)):
		threat_met = true
		if rng.randf() < (dodge_chance(skill, c.wound(), c.ringing()) + float(p.get("dodge", 0.0))) * (0.55 if tactical_fury_t > 0.0 else 1.0):
			dodge_t = 0.45
			dodge_cool = 0.5
			if c.weapons.L and c.weapons.L.is_shield and (not tactical or c.hand_works("L")):
				dodge = "shield"
			elif style == "spear" or style == "great" or rng.randf() < 0.35:
				dodge = "back"
			elif rng.randf() < 0.5:
				dodge = "parry"
			else:
				dodge = "side"
				strafe = -strafe
			if state == "attack":
				state = "guard"   # (his own blow given up for it)
				attack = []
				tactical_warning = false
				tactical_opening = false
				tactical_mark = null
	if dodge_t > 0.0:
		if dodge == "side":
			inp.mx = strafe
			inp.mz = -0.6
			inp.sprint = true
		elif dodge == "back":
			inp.mz = -1.0
			inp.mx = strafe * 0.35
			inp.sprint = true
		elif dodge == "shield" and tw:
			# The shield into the blow's way: out toward his weapon, at its height.
			var d3: Vector3 = tw.global_position - me
			var right3 := Vector3(cos(c.yaw), 0, -sin(c.yaw))
			inp.off = {"x": clampf(-d3.dot(right3) * 1.5 - 0.15, -1.0, 0.6), "y": clampf((tw.global_position.y - me.y) * 0.9, -0.3, 1.0)}
			inp.offThrust = 0.45
			inp.mz = minf(float(inp.mz), 0.0)
		elif tw:
			var d2: Vector3 = tw.global_position - me
			var right := Vector3(cos(c.yaw), 0, -sin(c.yaw))
			_lerp_hand(clampf(-d2.dot(right) * 1.5, -1.0, 1.0), clampf((tw.global_position.y - me.y) * 0.9, -0.2, 1.0), dt * 14.0)
			inp.main = hand.duplicate()
			# Out to meet it, not a stab (past half a thrust the blade is driven along its own line
			# and could not be brought across into the blow's way).
			inp.thrust = 0.3
			inp.power = true
			think = 0.0
			if tactical and att_side == "L":
				_dual_hands(inp, gy, dt)
			return inp
	if keep_away != null and not cornered:
		# An archer draws while he circles and looses once the bow is full.
		if coordinated and p.get("bow", false) and Fighter.is_bow(w) and c.state == "stand" and dist < 12.0:
			_tactical_archer(dt, target, world, inp, w)
		elif p.get("bow", false) and w and str(w.design.get("shoots", "")) == "arrow" and c.state == "stand" and dist < 12.0:
			draw_t += dt
			if draw_t > 0.0:
				inp.power = true
				inp.faceAt = tp
				_lerp_hand(0.05, 0.55, dt * 8.0)
			if draw_t > 1.1 + (1.0 - diff) * 0.7:
				inp.power = false
				draw_t = -rng.randf_range(0.9, 2.2) * (1.3 - diff * 0.5)
		inp.main = hand.duplicate()
		return inp
	# (Enraged he also swings at the air, at nothing in particular, every couple of seconds:
	# a timer, not a chance a step, which left him standing nine seconds between swings.)
	if rage:
		air_t -= dt
	# A man does not walk up to the reach of his blade and then begin: from a step outside it
	# he starts the blow and steps in with it (they walked at the man like the dead, the blade
	# held still, and swung only once there: user).
	var step_in: bool = w != null and not big and keep_away == null and c.state == "stand" and dist < reach * (1.4 if style == "spear" else 1.7) and dist > reach * 0.9
	var judge := reach * (1.15 + 0.35 * (1.0 - skill))   # (a novice misjudges his length and swings short)
	var reserve := c.breath_reserve()
	var attack_breath := c.stamina >= reserve if reserve > 0.0 else c.stamina > (8.0 if rage else (20.0 + 15.0 * skill))
	var ready: bool = (dist < (judge if not big else swing_reach) or step_in or (rage and (dist < reach * 1.8 or air_t <= 0.0))) and attack_breath
	if colossal and not rage:
		ready = false   # (his blows are the colossus's own, _colossus: no swing of a bare fist like a weapon's)
	if state == "approach" or state == "guard":
		# On guard the blade moves: it weaves on its line, and near the man it is drawn back to
		# the shoulder, cocked for the blow, with a half-feint now and then.
		# (A giant over a small man keeps the still guard his blows are brought down from.)
		weave += dt * (2.2 + 1.2 * diff)
		var live_k := 0.0 if big else 1.0
		var near: float = clampf((reach * 2.2 - dist) / maxf(0.3, reach * 1.2), 0.0, 1.0) if w != null else 0.0
		var gx: float = 0.15 + live_k * (0.12 * sin(weave) + 0.3 * near * (0.6 + 0.4 * sin(weave * 0.37)))
		var gyy: float = gy + live_k * (0.1 * sin(weave * 1.31 + 1.0) + 0.25 * near)
		if style == "spear" and w and not big:
			# A spear is held couched, its point on the man's chest and never off him: who comes
			# in comes onto it. Only the point plays a little about its mark.
			var mk := _point_on(w, stab_mark(target, "chest"), dt, false, foe_down)
			gx = mk.x + 0.06 * sin(weave)
			gyy = mk.y + 0.05 * sin(weave * 1.31 + 1.0)
		_lerp_hand(gx, gyy, dt * (2.0 + diff * 4.0))
		think -= dt * (5.0 if rage else (1.0 - 0.5 * wary) * (1.4 if tactical_fury_t > 0.0 else 1.0))
		if think > 0.0 and diff > 0.45 and ready:
			var open: bool = float(target.get("stagger")) > 0.25 or target.state != "stand" or foe_fast < 0.35 or float(target.get("stamina")) < 15.0
			if open and rng.randf() < dt * (diff - 0.3) * 14.0:
				think = 0.0
		if style == "spear" and think > 0.0 and ready and dist > reach * 0.75 and dist < reach * 1.3:
			# A man walking onto a spear's point is met with it as he comes.
			var to_him: Vector3 = (tp - me)
			to_him.y = 0.0
			var closing: float = -to_him.normalized().dot(target.torso.linear_velocity - c.torso.linear_velocity)
			if closing > 0.7 and rng.randf() < dt * (1.0 + 9.0 * skill):
				think = 0.0
		if c.blood < DESPERATE_BLOOD and desperate_t <= 0.0 and not rage and c.state == "stand" and dist < reach * 2.2 and c.stamina > 8.0:
			desperate = true
			desperate_t = rng.randf_range(6.0, 9.0)
			think = 0.0
			ready = true
		# (In past the point a stab only pokes the shaft into him: back out first. Not a giant over
		# a small man, whose blows come down from where he stands, `ideal` above: held off there by
		# his long haft's point, he stood over a man on the sand ten seconds without a blow.)
		if inside_point and not desperate:
			ready = false
		if tactical and not c.hand_works(tactical_side):
			ready = false
		if tactical and world.order.get("shaken", false) and not desperate and incoming > 0.0:
			ready = false
		if coordinated and world.order.get("goal") is Vector3 and world.order.get("role") in ["assassin", "duelist"] \
				and incoming <= 0.0 and dist > S and (not adjusts_injury or (c.ringing() < 0.2 and not tactical_leg_hurt())) \
				and not _tactical_ambush(world, target) and world.tactics.flat(me - (world.order.goal as Vector3)).length_squared() > 0.36:
			ready = false
		if ready and think <= 0.0 and _tactical_begin(world, target):
			air_t = rng.randf_range(1.5, 3.0)
			if big:
				# A horizontal sweep goes over a prone target. Keep the
				# usual tell, stamina cost and recovery of a downward strike.
				if target.get("state") == "down" and ((c.boss_key == "cyclops" and w.crusher()) or (clinch_id == target.get_instance_id() and c.time < boss_shove_after)):
					giant_kind = "chop"
					attack = GIANT.chop
				else:
					attack = _giant_pick()
				feint_to = []
			else:
				giant_kind = ""
				var thrusts: bool = float((STYLES.get(style, STYLES.sword).attacks as Dictionary).get("thrust", 0.0)) > 0.0
				attack = _stab_for(ATTACKS.thrust if thrusts and dist > reach and rng.randf() < 0.5 else _pick_styled())
				feint_to = _pick(p.attacks) if diff > 0.6 and (not adjusts_injury or c.ringing() < 0.2) and rng.randf() < (diff - 0.6) * 0.4 else []
				# Two blades: the blow comes from either hand, the left nearly as often as the
				# right (its stab is the stroke itself: the point is not laid as the right's is).
				if dual() and (not adjusts_injury or _tactical_switch_ok()) and rng.randf() < 0.45:
					_swap_hands()
					stab_at = ""
			key = 0
			key_t = 0.0
			state = "attack"
			if tactical:
				tactical_warning = _tactical_ambush(world, target)
				tactical_mark = null
				tactical_target = target.get_instance_id()
				tactical_opening = coordinated and world.tactics.opening and w != null and stab_at == "" \
					and attack != ATTACKS.thrust and feint_to.is_empty() and world.tactics.announce_opening(world.entity, target)
				if tactical_warning:
					world.tactics.arena.say(c, "grunt", 0.75, "windup")
					feint_to = []
			if boss:
				boss_chain = 0
				feint_to = []
			lunge = dist > reach * 1.05
			_aim_for(target, me, big)
		if dist < (1.3 if rage else 1.0) * S and rng.randf() < dt * 0.15 * diff * float(p.get("kick", 1.0)) * (8.0 if rage else 1.0):
			inp.kick = true
		# A giant over a man down on the sand stamps on him between his blows, whenever the man lies
		# under his foot (the owner's #137: the giants hardly touched a man lying down; the Cyclops took
		# one bite of him in thirty seconds, swinging his hammer over him the whole time).
		if S >= GIANT_STAMP_S and String(target.get("state")) != "stand" and c.state == "stand" and c.kick_timer <= 0.0 and dist < 0.9 * S \
				and rng.randf() < dt * GIANT_STAMP_RATE * (0.6 + 0.6 * diff) and c.stomp_ready():
			inp.kick = true
		if S > 1.2 and dist < ideal * (0.5 if big else 0.7) and target.state == "stand":
			inp.mz = -1.0
			if rng.randf() < dt * 2.5:
				inp.kick = true
	if state == "attack" and not attack.is_empty():
		if key == 0:
			aim_low = 0.0
		var k_: Array = attack[key]
		var x: float = k_[0]
		var y: float = k_[1]
		var th: float = k_[2]
		var dur: float = k_[3]
		if key == attack.size() - 1 and aim_pick != null:
			y = y * 0.4 + float(aim_pick) * 0.6
		if stab_at != "" and w and not big:
			# A stab goes where its point is laid: on the mark, and held there while it is driven
			# (the line is taken from where the blade lies as the drive begins).
			var mk := _point_on(w, stab_mark(target, stab_at), dt, key == attack.size() - 1 and key_t > 0.35, foe_down)
			x = mk.x
			y = mk.y
		if big and foe_down and key == attack.size() - 1 and w != null:
			# (Where the head comes down, and how far out from him: down_reach.)
			var hd0: Vector3 = w.global_position + PD.quat_of(w) * Vector3(0, w.reach * 0.85, 0)
			if hd0.y < low_seen:
				low_seen = hd0.y
				low_h = Vector2(hd0.x - me.x, hd0.z - me.z).length()
		if aim_small != null and giant_kind != "" and giant_kind != "chop" and giant_kind != "thrust":
			# A sweep: drawn out to the side and round through him at his own height.
			y = clampf(float(aim_small) + y, -1.5, 0.6)
		elif key == attack.size() - 1 and aim_small != null:
			# Held at the end of the blow with the head still above the man, the blow is brought
			# lower, a little a frame, until the head is down on him: the pitch the mark asked
			# for is not always the pitch the haft takes (the hands pulled in to their reach, the
			# off arm stretched straight), and the cyclops held its hammer at the man's head
			# height half a metre short of him and never landed.
			if key_t >= 0.85 and w != null:
				var hd: Vector3 = w.global_position + PD.quat_of(w) * Vector3(0, w.reach * 0.85, 0)
				if hd.y > tp.y - 0.2 * tS:
					aim_low = maxf(-1.0, aim_low - 2.0 * dt)
			y = clampf(float(aim_small) + (y if giant_kind != "" else 0.0) + aim_low, -1.5, 0.6)   # the blow ends on the small man, wherever he is
			# and comes down through the middle of him, not past his shoulder: turned in from the
			# hand that holds it (laid straight ahead, a titan's blow went down a body's width
			# beside a man standing still before him, the width of its shoulders; as _point_on).
			var to_him: Vector3 = (boss_mark if boss_draw > 0.0 and not rage else tp) - w.grip_world() if w else Vector3.ZERO
			x = clampf(-wrapf(atan2(to_him.x, to_him.z) - c.yaw, -PI, PI) / (PI / 4.0), -0.9, 0.9) if w else 0.0
		var windup: float = (float(p.get("windup", 1.0)) if key == 0 else 1.0) * (0.6 if rage else (1.3 if desperate else 1.0)) * (1.25 - 0.4 * skill)
		if style == "spear" and key == 0 and not big:
			windup *= 0.35   # (its point already laid on the man: no drawing back of the arm, the stab is driven at once)
		if rage:
			x = clampf(x * 1.35, -2.0, 2.0)
		if big:
			# A giant's weapon is long and heavy: the stroke takes longer to come round, and the
			# blow is held at its end until the blade has finished its arc onto the man.
			windup *= 1.0 + (0.25 if key == 0 else 0.55) * (S - 1.0)
		var duration := dur * windup * 1.15
		if boss and w != null and key == 0:
			if boss_draw == 0.0:
				key_t = 0.0
				boss_draw = _boss_draw_time(duration)
				c.boss_warn(giant_kind if big else ("thrust" if stab_at != "" else "slash"), boss_draw)
			duration = boss_draw
			# Draw the point back at the shoulder instead of leaving it
			# level at the target for the whole warning.
			if giant_kind == "thrust" or stab_at != "":
				x = 0.72
				y = 0.35
				th = -0.45
		if boss_draw > 0.0 and key > 0 and not rage:
			inp.faceAt = boss_mark
		if tactical_warning and key == 0:
			duration = 0.55
		if coordinated and tactical_opening and key == 0:
			duration += 0.15
		if tactical_mark is Vector3 and key > 0:
			inp.faceAt = tactical_mark
		key_t += dt / duration
		var kk := minf(1.0, key_t)
		_lerp_hand(x, y, kk * kk)
		inp.thrust = th * kk
		inp.power = p.get("power", false) or key == attack.size() - 1 or rage or desperate
		if boss_draw > 0.0 and key == 0:
			inp.power = false
		if tactical_warning and key == 0:
			inp.power = false
		if lunge and c.state == "stand" and dist > reach * (1.05 if style == "spear" else SWEET_STOP):
			inp.mz = 1.0
			inp.mx = 0.0
			if desperate:
				inp.sprint = true
		elif not big and w != null and style != "short" and style != "spear" and c.state == "stand" and dist < reach * SWEET_IN:
			# Too close for the blade's outer part: he gives ground as he strikes, so it meets the
			# man where it is fastest (closing on, the inner half met him at a walk's pace).
			inp.mz = -0.8
			inp.mx = 0.0
		if not feint_to.is_empty() and key == 0 and key_t > 0.5:
			if style == "spear":
				stab_at = "head" if stab_at != "head" else "chest"   # (the point shown at one place, driven at another)
			else:
				attack = _stab_for(feint_to)
			feint_to = []
			key_t = 0.2
		var settle: float = 1.0 + (0.2 * S if big and key == attack.size() - 1 else 0.0) / maxf(0.05, dur * windup * 1.15)
		if attack == ATTACKS.thrust and key == attack.size() - 1 and not big:
			# A stab is held until it is driven home: drawn back and driven out along its line
			# from when the button goes down (key_t 0.5). Let go at the end of the key, the bots'
			# stabs stopped half drawn, the point never reaching the man (duel.gd).
			settle = maxf(settle, 0.5 + (Fighter.THRUST_DRAW + Fighter.THRUST_DRIVE + 0.1) / maxf(0.05, dur * windup * 1.15))
		if key_t >= settle:
			var watch_stroke: bool = coordinated and (world.tactics.counter or world.tactics.solo_riposte) \
				and stab_at == "" and attack != ATTACKS.thrust and is_instance_valid(c.weapons[att_side])
			if tactical and key == 0:
				tactical_mark = tp
				tactical_opening = false
				if watch_stroke:
					world.tactics.watch_swing(world.entity, target, c.weapons[att_side])
			if boss_draw > 0.0 and key == 0:
				boss_mark = tp
				boss_contacts = c.boss_contact
				c.boss_warn("", 0.0)
			key += 1
			key_t = 0.0
			if key >= attack.size() and low_seen < INF:
				# (The blow done: where its head came down to the sand, taken into down_reach.)
				if low_seen < tp.y + 0.35 * tS:
					down_reach = lerpf(down_reach, low_h, DOWN_REACH_LEARN) if down_reach > 0.0 else low_h
				low_seen = INF
			if key >= attack.size():
				if watch_stroke:
					world.tactics.finish_swing(c, tactical_target)
				if coordinated and world.tactics.regroup and tactical_target == target.get_instance_id() and is_instance_valid(c.weapons[att_side]):
					world.tactics.return_to_guard(world.entity, target)
				var chain := false
				if boss_draw > 0.0:
					boss_draw = 0.0
					if c.boss_contact == boss_contacts:
						_boss_missed()
						state = "guard"
						think = 0.0
						recover_t = 0.0
						return _boss_rest(dt, {"mx": 0.0, "mz": 0.0, "thrust": 0.0, "power": false})
					chain = boss_chain < c.boss_phase - 1 and not foe_down and c.state == "stand" and w != null and attack_breath
					if chain:
						boss_chain += 1
						attack = _boss_follow(big)
				else:
					# Two blades string their blows together, hand after hand, more than one does.
					var flurry: bool = dual() and not desperate and c.stamina > 30.0 and rng.randf() < (0.25 + 0.4 * diff) * (1.0 - wary)
					chain = flurry or (rage and c.stamina > maxf(15.0, reserve + 8.0) and rng.randf() < 0.85) or (diff > 0.5 and not desperate and rng.randf() < ((diff - 0.4) * 0.7 + float(p.get("combo", 0.0))) * (1.0 - wary) and c.stamina > 50.0)
					if chain and tactical:
						chain = not tactical_warning and _tactical_begin(world, target)
						if chain:
							tactical_target = target.get_instance_id()
					if chain:
						attack = _giant_pick() if big else _stab_for(_pick_styled())
				if chain:
					key = 0
					feint_to = []
					tactical_mark = null
					if dual() and (not adjusts_injury or _tactical_switch_ok()):
						_swap_hands()   # the next blow from the other hand
						if att_side == "L":
							stab_at = ""
				else:
					state = "guard"
					tactical_mark = null
					tactical_warning = false
					lunge = false
					desperate = false
					# (A man with a weapon strikes again sooner; a giant keeps his pace.)
					var brisk: bool = w != null and not big
					recover_t = ((0.25 + rng.randf() * 0.3) if brisk else (0.35 + rng.randf() * 0.4)) * (tempo_of(c.carry_share(w)) if w != null and tempo_on else 1.0)
					think = (1.75 - 1.25 * diff) * ((0.35 + 0.7 * rng.randf()) if brisk else (0.5 + rng.randf())) * float(p.get("think", 1.0)) * (1.0 + 0.6 * wary)
	# Once the weapon is committed he cannot replace the announced move with
	# a close kick, shove or jab from the spare hand during the same swing.
	if boss and state == "attack" and w != null and not rage:
		inp.erase("kick")
		inp.main = hand.duplicate()
		if dual():
			_dual_hands(inp, gy, dt)
		_react(dt0, inp)
		return inp
	# Bare-handed: jab when in reach.
	# Close in: a shove now and then, more when the other man is off balance or tired.
	if (not boss or not big) and dist < 0.9 * S + 0.4 and c.state == "stand" and state != "attack" and (reserve <= 0.0 or c.can_spare_shove_breath()) and rng.randf() < dt * diff * float(p.get("shove", 1.0)) * (3.0 if rage else (4.0 if style == "spear" else 1.0)) * (0.25 + (0.9 if float(target.get("stagger")) > 0.4 or float(target.get("stamina")) < 35.0 else 0.0)):
		inp.shove = true
	# A giant with a man in against him, under the swing of his weapon, puts him off with a shove, a blow or no (a man as near as
	# that has nothing to fear of the weapon: a Minotaur swung at a man pressed to his belly for fifteen seconds and never touched
	# him, the owner's #137, "that they have an answer to everything").
	# (Not the colossus: his crush, punt and stamp are his answer to a man that near, and a shove cut his fist off before it fell.)
	var close_answers: bool = S >= GIANT_STAMP_S and not bool(c.mods.get("colossus", false))
	if (not boss or not big) and close_answers and c.state == "stand" and String(target.get("state")) == "stand" and dist < GIANT_SHOVE_IN * S and (c.can_spare_shove_breath() if reserve > 0.0 else c.stamina > 40.0) \
			and rng.randf() < dt * GIANT_SHOVE_RATE * (0.6 + 0.6 * diff):
		inp.shove = true
	# (Or a kick: it shoves him off as well, and may take his legs from under him: a man down is under his foot.)
	if close_answers and c.state == "stand" and String(target.get("state")) == "stand" and dist < GIANT_SHOVE_IN * S and c.kick_timer <= 0.0 \
			and rng.randf() < dt * GIANT_CLOSE_KICK_RATE * (0.6 + 0.6 * diff):
		inp.kick = true
	# A throwing weapon in hand and the man in range: let it fly.
	if w and w.design.get("throwable", false) and dist > 2.8 and dist < 8.0 and c.state == "stand" \
			and (not coordinated or state != "attack") and (not adjusts_injury or tactical_side == "R") and rng.randf() < dt * 0.5:
		inp.throw = true
		inp.throwPower = 0.85
	# A giant's bare fist goes down at the man's face (`jabAt`), and he stoops to bring it there:
	# thrown straight out from his own shoulder it passed a metre over the man's head, and he
	# never landed a blow (user: the giant whose hammer broke could not attack any more).
	if over_small and not rage and dist < 1.6 * S and c.state == "stand":
		var hd = target.get("head")
		inp.jabAt = (hd.global_position as Vector3).lerp(tp, 0.35) if hd is Node3D else tp
	if dist < (1.25 if rage else 0.95) * S and c.state == "stand" and c.stamina > 15.0:
		jab_cd -= dt
		if jab_cd <= 0.0:
			var side := ""
			if not c.weapons.R and (not tactical or c.hand_works("R")):
				side = "R"
			elif not c.weapons.L and not c.two_handed and (not tactical or c.hand_works("L")):
				side = "L"
			if side != "":
				inp["jab" + side] = true
				jab_cd = (0.9 - 0.4 * diff) * (0.6 + rng.randf() * 0.8) * (0.4 if rage else 1.0)
	if rage:
		# Blind and mad with it: he does not see the man, only hears and feels him. Where he
		# thinks the man is gets set when the man is close enough to hear (within two of his
		# own heights) or hits him, with a wide error, and goes stale otherwise; most of the
		# time he lurches some other way altogether, turning as he goes and lashing out at the
		# air, and bears down on his idea of the man only now and then. (He went straight for
		# the man as if he saw him: user.)
		panic_t -= dt
		if dist < 2.0 * S or float(c.get("stagger")) > 0.15:
			rage_goal = tp + Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)) * 0.6 * S
			rage_known = true
		if panic_t <= 0.0:
			panic_t = rng.randf_range(0.5, 1.4)
			var at_goal: bool = rage_known and rng.randf() < 0.45
			var dir_: Vector3 = (rage_goal - me) if at_goal else Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0))
			dir_.y = 0.0
			panic_off = dir_.normalized() * 3.0 * S if dir_.length() > 0.05 else Vector3(0, 0, 3.0 * S)
			panic_mx = rng.randf_range(-1.0, 1.0)
		inp.faceAt = me + panic_off
		inp.mx = panic_mx * 0.6
		inp.mz = 1.0 if (me + panic_off).distance_to(me) > 0.5 else 0.0
		if dist < reach * 0.7:
			inp.mz = rng.randf_range(-0.4, 0.8)
		# Kicking out and punching with the free fist in the middle of the strokes.
		if dist < 1.6 * S and c.state == "stand" and rng.randf() < dt * 1.2:
			inp.kick = true
		if dist < 1.4 * S and not c.weapons.L and not c.two_handed and rng.randf() < dt * 2.0:
			inp.jabL = true
	inp.main = hand.duplicate()
	if dual() or (tactical and att_side == "L"):
		_dual_hands(inp, gy, dt)
	if colossal and not rage:
		_colossus(dt, target, tp, dist, inp)
	_react(dt0, inp)
	# A hand that does not work does not strike: a broken arm hanging was jabbed with all the same.
	if inp.has("jabR") and not c.hand_works("R"):
		inp.erase("jabR")
	if inp.has("jabL") and not c.hand_works("L"):
		inp.erase("jabL")
	if tactical:
		if inp.has("shove") and not c.hand_works("R") and not c.hand_works("L"):
			inp.erase("shove")
		if coordinated:
			_tactical_short_move(world, target, inp)
		_tactical_position(world, target, inp, incoming)
	if not tactical or not (tactical_mark is Vector3 or inp.has("faceAt")):
		_round_the_cover(inp, world, me, tp, dist, reach)
	return inp

func committed_attack() -> bool:
	return state == "attack" or grab_reach > 0.0 or c.throw_anim != null

func tactical_leg_hurt() -> bool:
	return tactical_weak.legR or tactical_weak.legL

func _tactical_injury(dt: float) -> void:
	for side in ["R", "L"]:
		_tactical_sample(side, c.arm_func(side), not c.hand_works(side), dt)
		var mobility := c.leg_func(side)
		_tactical_sample("leg" + side, mobility, mobility <= 0.0 or c.leg_broken(side), dt)
	_tactical_sample("body", c.torso.function(), c.torso.severed, dt)
	if state == "attack" and key == 0 and (not c.hand_works(att_side) \
			or (is_instance_valid(style_w) and c.weapons[att_side] != style_w and not dual())):
		_tactical_cancel()
	if committed_attack() or c.holding != null:
		return
	if c.state == "stand" and c.weapons.L != null and c.weapons.L.is_stub() and not c.fixed_hand.L:
		c.release("L")
	tactical_side = "R"
	var right := _tactical_weapon("R")
	var left := _tactical_weapon("L")
	if c.hand_works("L") and (not c.hand_works("R") or (left != null and (right == null or (tactical_weak.R and not tactical_weak.L)))):
		tactical_side = "L"
	if tactical_side != att_side:
		_swap_hands()

func _tactical_switch_ok() -> bool:
	var other := "R" if att_side == "L" else "L"
	return _tactical_weapon(other) != null and not tactical_weak[other]

func _tactical_sample(part: String, ability: float, unusable: bool, dt: float) -> void:
	if unusable:
		tactical_weak[part] = true
		tactical_clock[part] = 0.0
		return
	var hurt: bool = tactical_weak[part]
	var crossing := ability > 0.60 if hurt else ability < 0.45
	if crossing:
		tactical_clock[part] += dt
		if float(tactical_clock[part]) >= (0.5 if hurt else 0.25):
			tactical_weak[part] = not hurt
			tactical_clock[part] = 0.0
	else:
		tactical_clock[part] = 0.0

func _tactical_weapon(side: String) -> Weapon:
	var w: Weapon = c.weapons[side]
	if w == null or w.is_stub() or not c.hand_works(side):
		return null
	if w.is_shield:
		# An ordinary fighter who cannot stand and has lost the blade
		# can still swing the shield with the surviving arm.
		if not ground_armed:
			return null
		var opposite := "R" if side == "L" else "L"
		var blade: Weapon = c.weapons[opposite]
		if blade != null and not blade.is_shield and not blade.is_stub() and c.hand_works(opposite):
			return null
	if (c.two_handed or Fighter.is_bow(w)) and not c.bow_hands_ok():
		return null
	return w

func _tactical_guard_side() -> float:
	var right: bool = tactical_weak.R or tactical_weak.legR
	var left: bool = tactical_weak.L or tactical_weak.legL
	if right and not left and c.hand_works("L"):
		return 1.0
	if left and not right and c.hand_works("R"):
		return -1.0
	if tactical_weak.body:
		return 1.0 if c.hand_works("L") else (-1.0 if c.hand_works("R") else 0.0)
	return 0.0

func _tactical_begin(world: Dictionary, target: Node3D) -> bool:
	return not world.has("tactics") or not world.get("coordinated", true) or world.tactics.begin(world.entity, target)

func _tactical_cancel() -> void:
	state = "guard"
	attack = []
	feint_to = []
	tactical_warning = false
	tactical_opening = false
	tactical_mark = null
	think = maxf(think, 0.2)

func can_close_with_bow() -> bool:
	return draw_t <= 0.0 and not committed_attack() and c.kick_timer <= 0.0 and c.can_stand() \
			and _can_plant_kick() and not tactical_leg_hurt() and c.bow_hands_ok() \
			and (Fighter.is_bow(c.weapons.R) or Fighter.is_bow(c.weapons.L))

func _close_for_kick(world: Dictionary, target: Fighter, inp: Dictionary) -> bool:
	var foe := target.torso.global_position
	var delta := foe - c.torso.global_position
	delta.y = 0.0
	inp.faceAt = foe
	if delta.length_squared() > 0.82 * 0.82:
		_tactical_move(world, inp, foe, foe, 0.75)
	elif c.stamina > c.breath_cost(12.0) and ArenaMap.line_clear(world.get("obstacles", []), c.torso.global_position, foe) and _tactical_begin(world, target):
		inp.kick = true
		return true
	return false

# Two shield-only survivors should not wait for one another to lead.
# Nor should they follow a bow out to shooting range.
static func _melee_support(ally: Fighter) -> bool:
	if ally is Beast:
		return true
	if Fighter.is_bow(ally.weapons.R) or Fighter.is_bow(ally.weapons.L):
		return false
	if ally.hand_works("R") and ally.hand_works("L"):
		return true
	for side in ["R", "L"]:
		var w: Weapon = ally.weapons[side]
		if ally.hand_works(side) and w != null and not w.is_shield and not w.is_stub():
			return true
	return false

func _tactical_pause(dt: float, target: Node3D, world: Dictionary, inp: Dictionary) -> bool:
	if state == "attack" or c.state != "stand" or c.holding != null or recover_t > 0.0 or grab_reach > 0.0:
		return false
	var order: Dictionary = world.order
	var foe: Vector3 = target.torso.global_position
	if world.get("coordinated", true) and p.get("sprint", false) and p.get("think", 1.0) == 0.15 and not tactical_roared and c.vitality() < 0.5:
		tactical_roared = true
		tactical_roar_t = 0.6
		world.tactics.arena.say(c, "scream", 1.0, "rampage")
	if tactical_roar_t > 0.0:
		tactical_roar_t -= dt
		inp.main = {"x": 0.92, "y": 1.0}
		inp.off = {"x": -0.92, "y": 1.0}
		inp.faceAt = foe
		if tactical_roar_t <= 0.0:
			tactical_fury_t = 5.0
		return true
	if order.get("retreat") is Vector3:
		_tactical_move(world, inp, order.retreat, foe, 0.8)
		_tactical_show_guard(inp)
		return true
	if bow_back_until > c.time and c.bow_hands_ok() and (Fighter.is_bow(c.weapons.R) or Fighter.is_bow(c.weapons.L)):
		var away := c.torso.global_position - foe
		away.y = 0.0
		if away.length_squared() < 1.8 * 1.8:
			inp.faceAt = foe
			if c.kick_timer <= 0.0:
				_tactical_move(world, inp, foe + away.normalized() * 3.0, foe, 0.8)
			return true
		bow_back_until = 0.0
	if order.get("close_on") == target and target.fights_down() and target.net_timer <= 0.0 \
			and not is_instance_valid(target.grabbed_by) and can_close_with_bow():
		if _close_for_kick(world, target, inp):
			bow_back_until = c.time + Fighter.KICK_TIME + 1.0
			world.tactics.end_advance()
		return true
	var shield: Weapon = c.weapons[tactical_side]
	if world.get("adjusts_injury", true) and shield != null and shield.is_shield and c.hand_works(tactical_side) and not c.hand_works("L" if tactical_side == "R" else "R"):
		var pos := c.torso.global_position
		var gap := pos.distance_squared_to(foe)
		var fallback: bool = world.tactics.ground_handoff and c.S < GIANT_STAMP_S and target.fights_down() \
				and target.net_timer <= 0.0 and not is_instance_valid(target.grabbed_by)
		if gap < 1.25 and c.kick_timer <= 0.0 and not tactical_leg_hurt() and _tactical_begin(world, target):
			inp.kick = true
			shield_wait = 0.0
		else:
			var safety = null
			var closest := 16.0
			for ally in world.get("allies", []):
				if not is_instance_valid(ally) or ally == c or not ally.alive or ally.petrified or ally.state != "stand":
					continue
				if fallback and not _melee_support(ally):
					continue
				var dist: float = pos.distance_squared_to(ally.torso.global_position)
				if dist < closest:
					safety = ally.torso.global_position
					closest = dist
			if safety is Vector3:
				shield_wait = 0.0
				_tactical_move(world, inp, safety, foe, 0.55)
			else:
				shield_wait = shield_wait + dt if fallback and c.kick_timer <= 0.0 else 0.0
				if fallback and shield_wait >= 1.5 and not tactical_leg_hurt() and _can_plant_kick():
					if _close_for_kick(world, target, inp):
						shield_wait = 0.0
				elif gap < 4.0:
					inp.mz = -0.4
		_tactical_show_guard(inp)
		return true
	return false

func _tactical_position(world: Dictionary, target: Node3D, inp: Dictionary, incoming: float) -> void:
	if state == "attack" or c.state != "stand" or recover_t > 0.0 or dodge_t > 0.0 or react_t > 0.0 or incoming > 0.0:
		return
	if inp.get("kick", false) or inp.get("shove", false) or inp.get("jabR", false) or inp.get("jabL", false):
		return
	var foe: Vector3 = target.torso.global_position
	var order: Dictionary = world.order
	var dazed: bool = world.get("adjusts_injury", true) and c.ringing() >= 0.2
	if order.get("role") == "guard":
		inp.mx = 0.0
		inp.mz = minf(0.0, float(inp.mz))
		_tactical_show_guard(inp)
	elif order.get("goal") is Vector3 and (order.role == "screen" or (not tactical_leg_hurt() and not dazed)):
		_tactical_move(world, inp, order.goal, foe, 0.75)
	elif world.get("coordinated", true) and not world.tactics.can_begin(world.entity, target) and not tactical_leg_hurt() and not dazed:
		inp.mx = strafe * 0.65
		inp.mz = minf(0.25, float(inp.mz))
	elif tactical_leg_hurt():
		inp.mx = 0.0
		inp.mz = clampf(float(inp.mz), -0.45, 0.65)
	elif order.get("role") == "pursuit" and not dazed and c.stamina > 35.0 and inp.mz > 0.0 \
			and c.torso.global_position.distance_squared_to(foe) > 9.0:
		# Use the same sprint input and breath cost as a player. Cover and
		# hazard avoidance still have the final say over the approach.
		inp.mz = 1.0
		inp.sprint = true
	if order.get("shaken", false):
		inp.mz = minf(float(inp.mz), 0.45)
		_tactical_show_guard(inp)
	if not dazed:
		match order.get("adapt", ""):
			"shove":
				if c.torso.global_position.distance_squared_to(foe) < 3.5:
					inp.mz = -0.6
				_tactical_show_guard(inp)
			"rush":
				inp.mz = minf(0.0, float(inp.mz))
				_tactical_show_guard(inp)
			"flank":
				if tactical_leg_hurt():
					return
				var v: Vector3 = target.torso.linear_velocity
				var side := Vector3(cos(c.yaw), 0.0, -sin(c.yaw))
				inp.mx = clampf(v.dot(side) * 0.35, -0.7, 0.7)
				inp.faceAt = foe

	# Raise just the shield hand. Keep the existing route, sprint and weapon
	# mark. No thrust, which would also make the fighter lunge.
	if order.has("cover_until") and world.get("coordinated", true) and world.tactics.now < order.cover_until \
			and not world.tactics._front_committed(world.entity) and c.held_item == null and c.holding == null \
			and not is_instance_valid(c.grabbed_by) and c.net_timer <= 0.0 and not c.limp and not c.petrified \
			and not inp.get("power", false) and not inp.get("throw", false) and not inp.has("ability") \
			and not inp.get("grab", false) and float(inp.get("charging", 0.0)) <= 0.0:
		for side in ["L", "R"]:
			var shield: Weapon = c.weapons[side]
			if is_instance_valid(shield) and shield.is_shield and shield.holder == c and c.hand_works(side) and c.reach[side] == null:
				inp["main" if side == c.two_side else "off"] = {"x": 0.36 if side == "L" else -0.36, "y": 0.75}
				break

func _tactical_move(world: Dictionary, inp: Dictionary, goal: Vector3, focus: Vector3, speed: float) -> bool:
	var from := c.torso.global_position
	var step = world.tactics.route(from, goal)
	inp.mx = 0.0
	inp.mz = 0.0
	inp.sprint = false
	inp.faceAt = focus
	if not step is Vector3:
		return false
	var toward := Vector3(step.x - from.x, 0.0, step.z - from.z)
	if toward.length_squared() < 0.16:
		return false
	var forward := Vector3(focus.x - from.x, 0.0, focus.z - from.z).normalized()
	if forward.length_squared() < 0.1:
		forward = Vector3(sin(c.yaw), 0.0, cos(c.yaw))
	var dir := toward.normalized() * speed
	inp.mx = dir.dot(Vector3(forward.z, 0.0, -forward.x))
	inp.mz = dir.dot(forward)
	return true

func _tactical_show_guard(inp: Dictionary) -> void:
	if c.hand_works("R"):
		inp.main = {"x": 0.2, "y": 0.7}
	if c.hand_works("L"):
		inp.off = {"x": -0.3, "y": 0.7}

func _tactical_short_move(world: Dictionary, target: Node3D, inp: Dictionary) -> void:
	if state == "attack":
		inp.erase("jabR")
		inp.erase("jabL")
	if state == "attack" or (inp.get("shove", false) and c.shove_cool > world.tactics.now) \
			or (inp.get("kick", false) and (c.kick_timer > 0.0 or not c.can_stand())):
		inp.erase("shove")
		inp.erase("kick")
	if inp.get("kick", false) or inp.get("shove", false) or inp.get("jabR", false) or inp.get("jabL", false):
		if _tactical_begin(world, target):
			if inp.get("shove", false):
				inp.erase("kick")
				inp.erase("jabR")
				inp.erase("jabL")
			elif inp.get("kick", false):
				inp.erase("jabR")
				inp.erase("jabL")
		else:
			inp.erase("shove")
			inp.erase("kick")
			inp.erase("jabR")
			inp.erase("jabL")

func _tactical_ambush(world: Dictionary, target: Node3D) -> bool:
	if world.order.get("role") != "assassin" or (world.get("adjusts_injury", true) and (tactical_leg_hurt() or c.ringing() >= 0.2)):
		return false
	var buddy = world.order.get("buddy")
	if not is_instance_valid(buddy) or not buddy.alive or buddy.state != "stand":
		return false
	var at: Vector3 = target.torso.global_position
	var own: Vector3 = c.torso.global_position - at
	var ally: Vector3 = buddy.torso.global_position - at
	return Vector2(own.x, own.z).normalized().dot(Vector2(ally.x, ally.z).normalized()) < 0.72

func medic_hp_ready(patient: Fighter) -> bool:
	return patient.alive and not patient.petrified and patient.blood < 80.0

func medic_available() -> bool:
	return (ability_t <= 0.0 or is_instance_valid(tactical_heal)) and (c.hand_works("R") or c.hand_works("L"))

func _tactical_medic(dt: float, world: Dictionary, inp: Dictionary) -> bool:
	var patient: Fighter = world.order.get("patient")
	var pos := c.torso.global_position
	var ready: bool = not committed_attack() and c.holding == null and c.state == "stand" and recover_t <= 0.0 \
		and is_instance_valid(patient) and medic_hp_ready(patient) and (c.hand_works("R") or c.hand_works("L")) \
		and world.tactics.visible(pos, patient.torso.global_position)
	if tactical_heal_t > 0.0 and (not ready or patient != tactical_heal or tactical_heal_hurt != tactical_hurt \
			or Vector2(pos.x - tactical_heal.torso.global_position.x, pos.z - tactical_heal.torso.global_position.z).length() >= 1.4):
		tactical_heal = null
		tactical_heal_t = 0.0
		ability_t = maxf(ability_t, 2.0)
		return false
	if not ready or ability_t > 0.0:
		return false
	var dest := patient.torso.global_position
	var gap := Vector2(pos.x - dest.x, pos.z - dest.z).length()
	if gap >= 1.4:
		var moving := _tactical_move(world, inp, dest, dest, 1.0)
		inp.sprint = moving and gap > 4.0 and not tactical_leg_hurt()
		return moving
	if tactical_heal == null:
		tactical_heal = patient
		tactical_heal_hurt = tactical_hurt
		tactical_heal_t = 1.0
		world.tactics.arena.say(c, "grunt", 0.65, "heal")
	inp.faceAt = dest
	inp.crouch = true
	var bandage := {"x": 0.1, "y": -0.5}
	if c.hand_works("L"):
		inp.off = bandage
	else:
		inp.main = bandage
	tactical_heal_t -= dt
	if tactical_heal_t <= 0.00001:
		tactical_heal_t = 0.0
		inp.ability = {"type": "heal", "target": patient}
		ability_t = rng.randf_range(p.cooldown[0], p.cooldown[1])
		tactical_heal = null
	return true

func _tactical_archer(dt: float, target: Node3D, world: Dictionary, inp: Dictionary, w: Weapon) -> void:
	var from := w.global_position + Vector3.UP * 0.15
	var tp: Vector3 = target.torso.global_position
	if not world.tactics.arrow_lane(world.entity, target, from):
		tactical_lanes_t += dt
		draw_t = minf(draw_t, 0.0)
		if tactical_lanes_t >= 0.6:
			var goal = tactical_lane_goal
			if goal == null or c.torso.global_position.distance_squared_to(goal) < 0.3:
				goal = world.tactics.arrow_position(world.entity, target)
				tactical_lane_goal = goal
			if goal is Vector3:
				if _tactical_move(world, inp, goal, tp, 0.75):
					return
				tactical_lane_goal = null
		inp.mx = 0.0
		inp.mz = minf(0.0, float(inp.mz))
		_tactical_show_guard(inp)
		return
	tactical_lanes_t = 0.0
	tactical_lane_goal = null
	draw_t += dt
	if draw_t > 0.0:
		inp.power = true
		inp.faceAt = tp
		_lerp_hand(0.05, 0.55, dt * 8.0)
	if draw_t > 1.1 + (1.0 - diff) * 0.7 and world.tactics.arrow_ready(target):
		inp.tactical_bow_release = true
		if world.tactics.volleys:
			inp.tactical_bow_draw = draw_t
		inp.power = false
		draw_t = -rng.randf_range(0.9, 2.2) * (1.3 - diff * 0.5)

## A map's cover between him and the man he goes at (ArenaMap.way): he goes round it, looking where he goes, and at the man again when the way is clear.
func _round_the_cover(inp: Dictionary, world: Dictionary, me: Vector3, tp: Vector3, dist: float, reach: float) -> void:
	if not map_aware or c.state != "stand":
		return
	var obs: Array = world.get("obstacles", [])
	if obs.is_empty() or float(inp.get("mz", 0.0)) < 0.2 or dist < reach * 0.9:
		return
	var dir := ArenaMap.way(String(world.get("map", "")), obs, me, tp)
	if dir == Vector3.ZERO:
		return
	inp.faceAt = me + dir * 4.0
	inp.mx = 0.0
	inp.mz = maxf(0.6, float(inp.mz))

## A hammer lost in mid-swing cannot leave its stroke (or a shove with it)
## pending. Keep a real pickup, hold or recovery, and never grant a new item.
func _giant_weapon_state(target: Node3D, adjusts_injury: bool) -> void:
	var lost: bool = target is Fighter and c.S > target.S * 1.5 and c.held_item == null and (not c.hand_works("R") or c.weapons.R == null)
	if adjusts_injury and tactical_side == "L" and _tactical_weapon("L"):
		lost = false   # an ordinary fighter can use his remaining blade
	if c.mods.get("colossus", false) and c.hand_works("R") and c.hand_works("L"):
		lost = false   # Polyphemus is normally bare-handed
	if lost == giant_disarmed:
		return
	giant_disarmed = lost
	rearm_time = 0.0
	state = "guard"
	attack = []
	feint_to = []
	think = 0.0
	if boss_draw > 0.0 or boss_shove_t > 0.0 or cmove != "":
		c.boss_warn("", 0.0)
	boss_draw = 0.0
	_cancel_counter()
	cmove = ""
	cmove_side = "R"

func _free_hand() -> String:
	if not c.weapons.R and c.hand_works("R"):
		return "R"
	if not c.weapons.L and not c.two_handed and c.hand_works("L"):
		return "L"
	return ""

func _can_plant_kick() -> bool:
	for side in ["L", "R"]:
		if c.leg_broken(side) or c.leg_func(side) < 0.3 or c.by_name["thigh" + side].hanging or c.by_name["shin" + side].hanging:
			return false
	return true

func _foe_getting_up(target: Node3D) -> bool:
	return target is Fighter and ((target.state == "rising" and not target.kneeling) or target._recovering_from_fall())

## A giant no longer carrying his weapon closes to the reach of his feet.
## Use the same timed, contact-only actions as the colossus. The shield can
## guard, but cannot grab or punch. A downed man can be stamped on.
func _disarmed_orders(dt: float, target: Node3D, world: Dictionary, inp: Dictionary) -> void:
	var tp: Vector3 = target.torso.global_position
	var me := c.torso.global_position
	var dist := Vector2(tp.x - me.x, tp.z - me.z).length()
	var feet := _can_plant_kick()
	var fist := _free_hand()
	var upright := c.state == "stand" and c.can_stand() and not c.petrified
	var capable := fist == cmove_side if cmove == "crush" else feet
	if cmove != "" and (not upright or (not cmove_fired and not capable)):
		c.boss_warn(cmove, 0.0)
		cmove = ""
		think = 0.15
	if not upright:
		inp.lieFace = c.fights_down()
		inp.mz = 1.0 if dist > c.S * 0.7 else 0.0
		return
	if c.weapons.L and c.weapons.L.is_shield and c.hand_works("L"):
		inp.off = {"x": -0.28, "y": -0.2}
	if cmove == "":
		think -= dt
		recover_t = maxf(0.0, recover_t - dt)
		if dist > 0.38 * c.S:
			inp.mz = 1.0
			inp.sprint = dist > c.S and feet and c.stamina > 30.0
			_round_the_cover(inp, world, me, tp, dist, c.S * 0.6)
		if think > 0.0 or recover_t > 0.0 or c.kick_timer > 0.0 or c.stamina < maxf(12.0, c.breath_reserve()) or c.shove_t > 0.0:
			return
		if c.campaign_boss_trial and _foe_getting_up(target):
			return
		var move := ""
		if feet and target.state != "stand" and dist < 0.70 * c.S:
			move = "stamp"
		elif fist != "" and dist < 0.62 * c.S and (not feet or rng.randf() < 0.4):
			move = "crush"
		elif feet and dist < 0.55 * c.S:
			move = "punt"
		if move == "" or not _tactical_begin(world, target):
			return
		cmove = move
		cmove_side = fist
		cmove_t = 0.0
		cmove_fired = false
		cmove_locked = false
		inp.sprint = false
	_colossus(dt, target, tp, dist, inp)

## The colossus's next move and the move under way (see `cmove`): picked by where the man is and how he
## is (standing or down) once his pause is out; each held to its own wind-up (the fist up over his head,
## the knee up and the foot behind), planted on his feet while it goes, then a short rest.
func _colossus(dt: float, target: Node3D, tp: Vector3, dist: float, inp: Dictionary) -> void:
	var S := c.S
	var boss := c.boss_phase > 0
	# (None of the bare-handed man's jabs and kicks: his blows are these.)
	inp.erase("jabR")
	inp.erase("jabL")
	inp.erase("jabAt")
	inp.erase("kick")
	if boss:
		inp.erase("shove")
	if c.state != "stand" or c.holding != null or grab_reach > 0.0 or follow_t > 0.0 or c.stamina < 12.0 or c.boss_open_t > 0.0:
		if boss and cmove != "":
			c.boss_warn(cmove, 0.0)
		cmove = ""
		return
	var foe_down: bool = target.get("state") != null and String(target.state) != "stand"
	# Never choose a new stomp on a recovering player. A kick already
	# committed to its mark still plays out and can be sidestepped.
	if c.campaign_boss_trial:
		if cmove == "" and _foe_getting_up(target):
			return
		if cmove in ["stamp", "punt"] and not cmove_fired and not _can_plant_kick():
			c.boss_warn(cmove, 0.0)
			cmove = ""
			return
	# A man who keeps out of his reach (backing off before him, a spear held out at him, standing off to throw) has a rock
	# thrown at him: torn up and hurled two-handed at his head (the owner's #137: Polyphemus took next to nothing of a man
	# who kept away from him, and he is the one who threw rocks after Odysseus's ship).
	boulder_t -= dt
	var rock_from := 0.9 if c.boss_phase >= 2 else BOULDER_FROM
	if cmove == "" and boulder_t <= 0.0 and dist > rock_from * S and dist < BOULDER_RANGE and c.stamina > 30.0:
		if boss:
			cmove = "boulder"
			cmove_t = 0.0
		else:
			inp.ability = {"type": "boulder", "target": target}
			c.spend_breath(12.0)
			boulder_t = rng.randf_range(BOULDER_EVERY.x, BOULDER_EVERY.y)
			return
	if cmove == "":
		cmove_t = 0.0
		var reserve := c.breath_reserve()
		if think > 0.0 or c.stamina < (reserve if reserve > 0.0 else 25.0):
			return
		var opts := {}
		if foe_down:
			if dist < 0.78 * S:
				opts["stamp"] = 3.0
			if dist < 0.6 * S:
				opts["crush"] = 1.0
		else:
			# (The fist steps in as it goes up (CRUSH_STAND): he stood at 0.65 to 0.75 of his size off a man before him,
			# where only a stamp was asked, and took 17 voxels of him in thirty seconds, #137.)
			if dist < (0.9 if c.boss_phase >= 2 else COLOSSUS_CRUSH_FROM) * S:
				opts["crush"] = 1.5
			if dist < COLOSSUS_PUNT_FROM * S:
				opts["punt"] = 1.0
			if dist < 0.78 * S:
				opts["stamp"] = 1.0
		if c.campaign_boss_trial and not _can_plant_kick():
			opts.erase("stamp")
			opts.erase("punt")
		if opts.is_empty():
			return
		var tot := 0.0
		for k in opts:
			tot += float(opts[k])
		var r := rng.randf() * tot
		for k in opts:
			r -= float(opts[k])
			cmove = String(k)
			if r <= 0.0:
				break
		cmove_t = 0.0
		cmove_fired = false
		cmove_locked = false
	if cmove_t == 0.0:
		cmove_wind = CRUSH_RAISE if cmove == "crush" else 0.2
		if boss:
			cmove_wind = _boss_draw_time(0.95 if cmove == "boulder" else cmove_wind)
			c.boss_warn(cmove, cmove_wind)
			boss_contacts = c.boss_contact
	cmove_t += dt
	# Planted: no step while the fist is up or the knee is back.
	inp.mx = 0.0
	inp.mz = 0.0
	inp.faceAt = tp
	if cmove == "stamp" or cmove == "punt":
		if (giant_disarmed or c.campaign_boss_trial) and cmove_t >= cmove_wind:
			if not cmove_locked:
				cmove_locked = true
				cmove_at = tp
			tp = cmove_at
		# (The right foot goes down the line of the right leg, half a metre off his middle: he turns a
		# little to the left of the man, so the man is on it. His left is (cos yaw, 0, -sin yaw).)
		inp.faceAt = tp if giant_disarmed and cmove == "punt" else tp + Vector3(cos(c.yaw), 0.0, -sin(c.yaw)) * 0.13 * S
		if boss and cmove_t < cmove_wind:
			# The arms go wide for balance before the foot comes up.
			inp.main = {"x": 1.25, "y": 0.58}
			inp.off = {"x": -1.25, "y": 0.58}
	var done := false
	match cmove:
		"boulder":
			# Lift the hands together. The projectile comes from the real
			# right hand, and spends its breath only once, at release.
			var lift := smoothstep(0.0, 0.72, cmove_t / cmove_wind)
			inp.main = {"x": 0.12, "y": -0.6 + lift * 1.85}
			inp.off = {"x": -0.12, "y": -0.6 + lift * 1.85}
			inp.crouch = lift < 0.5
			if cmove_t >= cmove_wind:
				inp.ability = {"type": "boulder", "target": target}
				c.spend_breath(12.0)
				boulder_t = rng.randf_range(BOULDER_EVERY.x, BOULDER_EVERY.y) * (0.8 if c.boss_phase >= 2 else 1.0)
				cmove = ""
				c.boss_open(1.1)
				if c.campaign_boss_trial:
					c.boulder_contacts = c.boss_contact
			return
		"crush":
			# The fist drawn up over his head, higher as the moment comes; the knees bend in the last half
			# second so the shoulder is down where the fist can reach him; the fist laid on his head where
			# he is a quarter of a second before it falls (a little ahead of where he is going) and not
			# followed after: a man who steps out as the body goes down is not hit. Then the fist is let go
			# at him, a slow punch (Fighter.CRUSH_SLOW), down from where it is.
			inp["main" if cmove_side == "R" else "off"] = {"x": 0.15 if cmove_side == "R" else -0.15, "y": 0.4 + 1.2 * clampf(cmove_t / cmove_wind, 0.0, 1.0)}
			inp.power = true
			if not cmove_locked:
				inp.mz = clampf((dist - CRUSH_STAND * S) / (0.3 * S), 0.0, 0.6)   # (stepping in as the fist goes up)
			if cmove_t >= cmove_wind - 0.55:
				inp.crouch = true
			if cmove_t >= cmove_wind - 0.25 and not cmove_locked:
				cmove_locked = true
				var hd = target.get("head")
				cmove_at = (hd.global_position as Vector3) if hd is Node3D else tp
				cmove_at += (target.torso.linear_velocity as Vector3) * 0.12
			if cmove_t >= cmove_wind:
				inp.crouch = true
				inp.crush = true
				inp.jabAt = cmove_at
				if cmove_side == "L":
					inp.jabAtAll = true
				if not cmove_fired:
					cmove_fired = true
					inp["jab" + cmove_side] = true
			done = cmove_fired and cmove_t > cmove_wind + Fighter.JAB_TIME * Fighter.CRUSH_SLOW + CRUSH_HOLD
		"stamp":
			# (Turned onto the man first: the foot goes down the line of the leg.)
			if not cmove_fired:
				if c.kick_timer > 0.0:
					cmove_fired = true
				elif cmove_t >= cmove_wind:
					if giant_disarmed:
						inp.kick = c.stomp_ready()
					else:
						inp.stamp = true   # (the foot comes up as soon as the man is under it)
				done = cmove_t > 1.2 and not cmove_fired   # (he could not get the man under his foot: no stamp)
			else:
				done = cmove_t > 0.45 and c.kick_timer <= 0.0
		"punt":
			if not cmove_fired:
				var along: Vector3 = tp + Vector3(cos(c.yaw), 0.0, -sin(c.yaw)) * 0.13 * S - c.torso.global_position
				if cmove_t >= cmove_wind and (giant_disarmed or absf(wrapf(atan2(along.x, along.z) - c.yaw, -PI, PI)) < 0.12 or cmove_t > 0.7):
					cmove_fired = true
					inp.kick = true
					if not giant_disarmed:
						inp.punt = tp
				else:
					done = cmove_t > 1.2
			else:
				if not giant_disarmed:
					inp.punt = tp
				done = cmove_t > 0.45 and (c.kick_timer <= 0.0 or (not giant_disarmed and c.punt_at == null))
		_:
			done = true
	if boss and cmove_t >= cmove_wind and cmove_t - dt < cmove_wind:
		c.boss_warn(cmove, 0.0)
		boss_contacts = c.boss_contact
	if done:
		cmove = ""
		cmove_t = 0.0
		think = (1.4 - 0.5 * diff) * (0.6 + 0.8 * rng.randf())
		if boss:
			if giant_disarmed:
				think = 0.0   # the opening below already gives the counter window
			if c.boss_contact == boss_contacts:
				_boss_missed()
			else:
				c.boss_open(1.1)

func _cancel_counter() -> void:
	if boss_shove_t > 0.0:
		c.boss_warn("shove", 0.0)
	boss_shove_t = 0.0
	clinch_follow = 0.0
	clinch_stamped = false
	clinch_id = 0

## Duck and drive the haft (or the free palm) at chest height. The final
## drive is aimed along the announced line, so sidestepping still works.
func _close_counter(dt: float, target: Node3D, dist: float, inp: Dictionary) -> bool:
	var bare := bool(c.mods.get("colossus", false))
	if giant_disarmed or (not c.weapons.R and not bare) or c.holding != null or c.state != "stand" or not (target is Fighter) or target is Beast or c.S < target.S * 1.5:
		_cancel_counter()
		return false
	var tp: Vector3 = target.torso.global_position
	var me := c.torso.global_position
	if clinch_stamped:
		# The stamp and the downward blow are alternatives. Let the
		# boot land and the player start to rise before drawing again.
		if c.kick_timer <= 0.0:
			clinch_stamped = false
			c.boss_open(0.85)
		return true
	if clinch_follow > 0.0:
		clinch_follow = maxf(0.0, clinch_follow - dt)
		if c.shove_t > 0.0:
			inp.crouch = true
			inp.faceAt = me + clinch_dir
			# If the opponent is caught between the knees, pull the
			# leading foot back to make room for a real planted stamp.
			inp.mz = -1.0 if dist < 0.46 * c.S else 0.0
			inp.clinchAt = Vector3(0.0, clinch_height - me.y, 0.69 * c.S)
			return true
		# A single stamp if the fallen opponent is actually underfoot.
		# Otherwise leave room for the downward weapon strike.
		if target.get_instance_id() == clinch_id and target.state == "down" and dist < 0.92 * c.S:
			# Polyphemus can get a runner right between his knees. A
			# planted foot cannot reach back there. Finish the backstep
			# before lifting it, stopping short of normal stamp range.
			if bare and dist < 0.26 * c.S and clinch_follow > 0.16:
				inp.faceAt = me + clinch_dir
				inp.mz = -1.0
				return true
			if c.kick_timer <= 0.0 and _can_plant_kick() and c.stomp_ready():
				inp.kick = true
				clinch_follow = 0.0
				clinch_stamped = true
			inp.faceAt = tp
			inp.mz = 0.7 if dist > 0.58 * c.S else 0.0
			return true
		clinch_follow = 0.0
	if boss_shove_t <= 0.0:
		# Never cancel a released blow, a held weapon or a missed blow's
		# opening. Prefer the counter while a high swing is still drawing.
		if target.state != "stand" or dist >= (0.45 if bare else CLINCH_IN) * c.S or c.time < boss_shove_after or c.shove_cool > c.time or not c.can_spare_shove_breath() or target.just_stood_from_fall():
			return false
		# A colossus cannot plant the announced stamp if the opponent
		# has run between his feet. Convert the unlifted foot to a brace.
		if bare and cmove == "stamp" and not cmove_fired and c.kick_timer <= 0.0 and dist < 0.26 * c.S and not c.stomp_ready():
			cmove = ""
			c.boss_warn("stamp", 0.0)
		if (state == "attack" and (key != 0 or key_t > 0.78)) or grab_reach > 0.0 or cmove != "" or c.kick_timer > 0.0 or follow_t > 0.0:
			return false
		boss_draw = 0.0
		state = "guard"
		think = 0.0
		recover_t = 0.0
		boss_shove_t = CLINCH_DRAW
		clinch_id = target.get_instance_id()
		clinch_dir = Vector3(sin(c.yaw), 0.0, cos(c.yaw))
		clinch_height = tp.y
		c.boss_warn("shove", boss_shove_t)
	if boss_shove_t > CLINCH_DRIVE and target.get_instance_id() == clinch_id:
		if dist > 0.04 * c.S:
			clinch_dir = Vector3(tp.x - me.x, 0, tp.z - me.z).normalized()
		clinch_height = lerpf(tp.y, target.head.global_position.y, 0.68)
	boss_shove_t = maxf(0.0, boss_shove_t - dt)
	var drive := smoothstep(0.0, CLINCH_DRIVE, CLINCH_DRIVE - boss_shove_t)
	inp.faceAt = me + clinch_dir
	inp.crouch = true
	inp.main = {"x": 0.4, "y": -0.5}
	inp.off = {"x": -0.4, "y": -0.5}
	inp.clinchAt = Vector3(0.0, clinch_height - me.y + (0.09 - 0.12 * drive) * c.S, lerpf(0.26, 0.70, drive) * c.S)
	inp.mz = drive * 0.8 if drive > 0.0 else (-0.7 if dist < 0.4 * c.S else 0.0)
	if boss_shove_t <= 0.0:
		c.boss_warn("shove", 0.0)
		boss_shove_after = c.time + CLINCH_COOL
		clinch_follow = 0.65
		inp.shove = true
		inp.clinch = true
	return true

## The moves that are not swings: going for a weapon lying about when empty-handed, and the
## big men's grab, hoist and hurl (or slam). Returns the whole input when it takes over.
func _wrestle(dt: float, target: Fighter, world: Dictionary, inp: Dictionary):
	var S := c.S
	var me := c.torso.global_position
	var tp: Vector3 = target.torso.global_position
	var dist := Vector2(tp.x - me.x, tp.z - me.z).length()
	# Empty-handed with a weapon lying nearer than the enemy: go and pick it up.
	var tactical := world.has("tactics")
	var adjusts_injury: bool = tactical and world.get("adjusts_injury", true)
	var arm := tactical_side if adjusts_injury else "R"
	if adjusts_injury and state != "attack" and p.get("bow", false) and not c.bow_hands_ok():
		for side in ["R", "L"]:
			if Fighter.is_bow(c.weapons[side]) and not c.fixed_hand[side]:
				c.release(side)
	if not c.weapons[arm] and c.holding == null and c.state == "stand" and c.kind != "beast" and c.hand_works(arm) and not bool(c.mods.get("colossus", false)) \
			and (not tactical or (state != "attack" and not c.two_handed)) and (not giant_disarmed or (cmove == "" and grab_reach <= 0.0 and rearm_time < 1.2)):
		var hand_p := c.hand_world(arm)
		var best = null
		var bd := minf(8.0, dist + 1.0)
		for w in world.get("loose", []):
			if not is_instance_valid(w) or w.holder != null or w.is_shield or w.alive_count() < 3 or w.is_stub() or (w == gave_up and gave_up_t > 0.0):
				continue
			# (A loose thing of the arena's, an amphora, a stool, MapProps: for one who has lost the weapon he came with, not for one sent in to fight with his fists.)
			if not came_armed and w.design.get("prop") != null:
				continue
			if adjusts_injury and Fighter.is_bow(w) and (not p.get("bow", false) or not c.bow_hands_ok()):
				continue
			# (To its grip, where the hand has to close: measured to the weapon's middle, a giant
			# stood over a broken hammer with its grip two metres off and went on standing there.)
			var gp: Vector3 = w.grip_world()
			var d := Vector2(gp.x - hand_p.x, gp.z - hand_p.z).length()
			if d < bd:
				bd = d
				best = w
		# A grip can be close in XZ but pinned under a body. Reaching
		# preempts every jab and kick. Break off under immediate threat,
		# even if the nearest loose weapon keeps changing within a pile.
		if best and S < GIANT_STAMP_S and dist < 2.0 * S:
			if c.time < pickup_retry:
				best = null
			else:
				if c.time - pickup_last > 0.2:
					pickup_started = c.time
				pickup_last = c.time
				if c.time - pickup_started >= 2.0:
					pickup_retry = c.time + 4.0
					best = null
		if best:
			if giant_disarmed:
				rearm_time += dt
			inp.faceAt = best.grip_world()
			inp.mz = 1.0 if bd > 0.35 else 0.0
			inp.crouch = bd < 1.5
			inp["main" if arm == "R" else "off"] = {"x": 0.0, "y": -1.0}
			inp["thrust" if arm == "R" else "offThrust"] = 0.8
			inp.grab = bd < 1.0
			if adjusts_injury:
				inp.tactical_pickup = best
				inp.tactical_hand = arm
			return inp
	grab_cool = maxf(0.0, grab_cool - dt)
	if S >= GIANT_STAMP_S and _close_counter(dt, target, dist, inp):
		return inp
	if boss_draw > 0.0:
		return null
	if boss_reaching and (c.holding != null or c.state != "stand" or grab_reach <= 0.0):
		boss_reaching = false
		c.boss_warn("grab", 0.0)
		if c.holding == null and c.state == "stand":
			_boss_missed()
			return _boss_rest(dt, inp)
	if c.holding == null:
		hold_move = ""
	if c.holding == null and follow_t > 0.0:
		follow_t -= dt
		var k := 1.0 - follow_t / 0.45
		inp.off = {"x": 0.6 - 0.2 * k, "y": 0.3 - 1.0 * k}
		inp.offThrust = 1.4 - 0.8 * k
		inp.main = {"x": 0.7, "y": 0.4}
		inp.mz = 0.2
		return _holding_hand(inp)
	# Giants and trolls now and then grab the nearest fighter and hurl him across the arena;
	# the weapon is the main threat, the grab the surprise (never before the first blows).
	# Seldom: a grab is the surprise of the fight, not its pattern (user: it came too often).
	if S < GIANT_GRAB_S and c.holding == null and grab_reach <= 0.0:
		grab_reach = 0.0
		return null
	var rage := c.enraged
	# A man down on the sand at his feet is there for the taking: he bends to pick him up more
	# readily than he snatches at one on his feet (armed, less: he mostly brings the weapon down
	# on him), and takes longer about the reach (bent over).
	var foe_down := target.state != "stand"
	var down_rate := GRAB_DOWN_RATE if not c.weapons.R and not c.weapons.L else GRAB_DOWN_RATE_ARMED
	# A man in against him, under the swing of his weapon, is there for the taking too: he reaches for him (#137: a Cyclops swung
	# over a man at his belly ten seconds and never touched him).
	var in_close: bool = dist < GIANT_SHOVE_IN * S and not foe_down and not bool(c.mods.get("colossus", false))
	# A grab used to catch the same player midway through getting up
	# after the shove and stamp, chaining a second fall before any input.
	var after_shove := c.time < boss_shove_after and target.get_instance_id() == clinch_id
	if S >= GIANT_GRAB_S and c.holding == null and dist < 0.8 * S + 0.7 and grab_cool <= 0.0 and (state != "attack" or rage or foe_down or in_close) and c.state == "stand" and cmove == "" and rng.randf() < dt * (0.5 if rage else (down_rate if foe_down else (GRAB_CLOSE_RATE if in_close else (0.3 if bool(c.mods.get("colossus", false)) else 0.12)))) \
			and _free_hand() != "" and not (after_shove and (foe_down or target._recovering_from_fall())) \
			and (not tactical or (state != "attack" and _tactical_begin(world, target))):
		grab_cool = 4.0
		grab_reach = GRAB_REACH * (GRAB_DOWN_REACH if foe_down else 1.0)
		hold_t = 0.0
		if c.boss_phase > 0 and (not c.weapons.R or not c.weapons.L):
			boss_reaching = true
			boss_grab_t = _boss_draw_time(0.55)
			c.boss_warn("grab", boss_grab_t)
	# The grab is a reach: the hand goes out and down at him, and closes on whatever of him it
	# gets to (tried at the one moment only, with the hand wherever the last stroke left it, it
	# closed on air nine times in ten, and a raging giant took fifteen seconds to get hold).
	# The hand that reaches is the one that takes hold: the free one (the sword hand reached
	# while the empty one, hanging at his side, closed on the man from a stride off, user).
	if grab_reach > 0.0 and c.holding == null and c.state == "stand":
		var gs := _free_hand()
		if gs == "":
			grab_reach = 0.0
			if boss_reaching:
				c.boss_warn("grab", 0.0)
				boss_reaching = false
			return null
		if boss_reaching and boss_grab_t > 0.0:
			boss_grab_t -= dt
			inp["main" if gs == "R" else "off"] = {"x": 1.05 if gs == "R" else -1.05, "y": 0.6}
			inp.faceAt = tp
			return inp
		grab_reach -= dt
		inp.grab = true
		inp.grabHands = gs
		inp.faceAt = tp
		var reach_to := {"x": 0.0, "y": clampf((tp.y - c.torso.global_position.y) / (0.45 * S), -1.4, 0.4)}
		# A man down on the sand: the hand goes right down onto him, and he stoops to it (the
		# fighter's `grabAt`; stood upright, the hand stopped a metre over him and closed on air).
		if foe_down or bool(c.mods.get("colossus", false)) or dist < GRAB_STOOP_IN * S:
			inp.grabAt = tp   # (a colossus stoops to a man standing too: his hand does not reach down to one else; nor any giant's to a man in at his belly, #137)
		# Out at arm's length and a step in, so the hand comes onto him (a hold now has to be
		# a touch, and a half-reach closed a hand's breadth short).
		if gs == "R":
			inp.main = reach_to
			inp.thrust = 1.0
		else:
			inp.off = reach_to
			inp.offThrust = 1.0
			inp.power = true
		inp.mz = 0.6 if dist > 0.4 * S else 0.0
		return inp
	grab_reach = 0.0
	if c.holding != null and c.holding.limb == null:
		grab_cool = (18.0 + rng.randf() * 8.0) * (0.35 if rage else 1.0)
		hold_t += dt
		inp.mz = 0.0
		inp.mx = 0.0
		if hold_move == "":
			# (A man picked up off the sand by a giant with no weapon is slammed down at his feet more often than thrown: thrown, he lay
			# ten metres off and the giant walked five seconds to him again, #137.)
			hold_move = "slam" if rng.randf() < (HOLD_SLAM_BARE if not c.weapons.R and not c.weapons.L else 0.5) else "throw"
		var T := hold_t
		var lift := minf(1.0, T / 0.9)
		inp.off = {"x": -0.2 + 0.3 * lift, "y": -1.6 + 3.1 * lift}
		inp.offThrust = 0.3 * lift
		if hold_move == "throw":
			if T > 1.2 and T <= 1.75:
				var k := minf(1.0, (T - 1.2) / 0.45)
				inp.off = {"x": -0.1 - 1.3 * k, "y": 1.5 - 0.3 * k}
				inp.offThrust = 0.3 - 1.4 * k
				inp.main = {"x": 0.9, "y": 0.2}
			elif T > 1.75:
				var k := minf(1.0, (T - 1.75) / 0.22)
				inp.off = {"x": -1.4 + 2.0 * k, "y": 1.2 - 0.9 * k}
				inp.offThrust = -1.1 + 2.6 * k
				inp.power = true
				if k >= 1.0:
					inp.throw = true
					inp.throwPower = 1.0
					follow_t = 0.45
		elif T > 1.1:
			var down := minf(1.0, (T - 1.1) / 0.25)
			inp.off = {"x": 0.1, "y": 1.5 - 3.1 * down}
			inp.offThrust = 0.3 + 0.5 * down
			inp.power = true
			var caught: float = c.holding.target.f.torso.global_position.y
			if (down >= 1.0 and caught < 1.1 * c.holding.target.f.S) or T > 1.9:
				inp.slam = true
		hold_side = String(c.holding.side)
		if c.boss_phase > 0 and c.boss_key == "giant" and (inp.get("throw", false) or inp.get("slam", false)):
			c.boss_open(1.4)
		return _holding_hand(inp)
	return null

## The hoist, the swing and the throw are written for the left hand holding; held in the right
## (a giant with no weapon), the same moves go to the right arm, mirrored, and the left one
## balances.
func _holding_hand(inp: Dictionary) -> Dictionary:
	if hold_side != "R":
		return inp
	var o: Dictionary = inp.get("off", {"x": -0.35, "y": 0.1})
	var mn: Dictionary = inp.get("main", {"x": 0.1, "y": 0.15})
	inp.main = {"x": -float(o.x), "y": float(o.y)}
	inp.off = {"x": -float(mn.x), "y": float(mn.y)}
	var th := float(inp.get("offThrust", 0.0))
	inp.offThrust = float(inp.get("thrust", 0.0))
	inp.thrust = th
	return inp
