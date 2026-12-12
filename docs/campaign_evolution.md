# Campaign Evolution playtest

This experiment starts on the `codex/campaign-evolution` branch from `main` at `8e4855d`, with giant balance at `8a70fce` and the prepared boss changes restored at `325ca00`. Use Godot 4.7.2 and the bundled native extension. Import `project.godot`, then run the main scene.

## Trying a run

1. Choose **Begin the campaign**. Select **Evolution** and **Legionary** to retain checkpoints. Ironman still starts a new run after a loss. A host chooses the rules for a new party in the lobby. Invitees need the same version, edition, protocol and arena data.
2. In the yard, look at the upcoming boss and try the optional coach lesson. At the gate, compare opponents, pay and terrain. Each chapter keeps all eight distinct encounters. Slots four and eight are bosses, and the last two encounters of the boss roster are the Hydra and the Dragon.
3. Watch for formations, an interrupted heal, a flanking attacker or a slower opponent after injury. The second wave follows its actual encounter id. Of 32 second waves, 18 retain the original opening, eight respond to a wounded first wave and six use timed arrivals. Three of those have a single reinforcement and their cards simply announce a second wave.
4. At slots 49 and 53 the first regular card can offer the centre challenge. Use its checkbox, C or the top gamepad face button. Everyone entering a party must agree within ten seconds. Holding the 3.5 m ring for 12 of the first 20 seconds pays an additional 15% of base pay upon victory. Earlier wins require 60% of the time actually fought. Ignoring it never changes victory.
5. Return to the coach after a boss to choose a reward. Specialization favors one family in future offers. It grants no combat bonus itself. Equip an unlocked skill to trigger its effect automatically when its conditions are met. When all slots are full, choose a skill to replace or save the reward for later. Twelve skills have two ranks, with equipped slots at boss wins one, two and four. Earned, unchosen rewards wait in the profile. The trophy wall and loss reports support rematches and practice.
6. Compare the five new settings and the original Temple Court. They include forest trees, sacred fire, shallow water, ice, vents and a choice of courts for the Dragon. Falling trees and rocks can knock fighters down and reduce blood once per event. They preserve enough blood for recovery without starting a second bleed. Turn off Immortal in Training to see the loss persist. Water and ice change movement.
7. Under graphics, switch **Enhanced creature details** independently of the original character quality setting. The Nemean Lion has a sand-coloured coat, dark brown mane and a light muzzle. Sculpt cells still attach to the physical parent voxels. Sound, music, warnings and the first boss introductions can be evaluated separately.

## Finding the courts

Check the rules on Continue or in the yard. A saved Original run keeps its current rules. In the full Evolution campaign, compare the arena headings above the gate portraits. The **last alternate** card carries the new map whenever the roster fits. Its portrait shows the live opponents and their contact shadows over a view captured in the actual court. Drag to turn the camera around the fighters. The background shifts slightly with the camera. The miniature beside the prize uses the play area and cover footprints of the full court.

| First opportunities | Court | What to look for |
| --- | --- | --- |
| 9 and 10 | Twilight Forest | Watch the two trees marked with pale bands |
| 17 and 18 | The Marsh | Compare the shallows with the two raised paths |
| 25 and 26 | The Temple Court | The original altar, fire pits, polished marble and glowing gold |
| 33 and 34 | The Lava Cave | Watch the marked vent and the falling rock |
| 41 and 42 | The Frozen Lake | Brake on ice, then on a rough patch |
| 64, laps 1 through 5 | The Dragon's Lair | The first card offers the lair. The Colosseum is also available |

The original Temple Court can also appear earlier through the classic gate draw. The Shattered Temple remains loadable by its old ID for compatibility. Other regular slots rotate the unlocked courts as compatible opponents allow. The first eight encounters keep their original arenas. Training opens all eight active arenas immediately, including the original Temple Court. In a party the chosen card determines the map for everyone.

### What to look for in a fight

* The first fight of a chapter can play a short introduction before the battle song. The crowd and combat effects remain audible during the handoff.
* The boss gauge keeps its diamonds and attack warnings. Mid-fight phase changes no longer display text across the screen. A saved practice fight can still start at a later phase.
* In Twilight Forest, six trees are fixed cover. The two pale-banded trunks lose wood where a solid hit connects. Thrown props, hard items from the bag and nearby blasts can chip wood. Soft food stops against the trunk without cutting it. Once support fails, watch for the warning and move aside. The trunk swings under gravity, then breaks free and stays where it lands. A lower cut leaves more mass in the falling tree. Contact damage depends on mass and impact speed, up to 45 blood per character. The stump and fallen log still block items. Protected openings and competing warnings still suppress the hazard.
* In the Colosseum, wind moves sand across the arena and the crowd scatters petals. In the Hippodrome, look for the two tracks behind the passing chariot. Sand detail scales down at lower quality.
* The Temple Court retains the original mosaic and sunset. Watch the glow and incense above the existing fires. In the Shattered Temple, collapsing marble sends up a brief dust cloud.
* In the Frozen Lake, look for frost spreading from cracking ice. The Dragon Lair has its own windblown ash, fires along the breaches and scorched landing marks.
* In the Marsh, watch for wakes and spray following actors in the shallows. The raised paths stay dry. In the Lava Cave, leave the glowing ring within two seconds. The falling rock costs 12 blood at the centre, eight halfway out and four at the rim. The rock chips the first surface under its path. The ground burst takes a separate patch from the side facing the vent and pushes the body outwards, with less force near the rim. Armour over a patch can break. The inner half of the radius knocks ordinary gladiators down. The ground stays hot for two seconds and slows movement. Entering late costs two blood once. The heat cannot chip voxels, push a fighter or charge anyone already hit by the rock. Cracks, sparks and hot stone track the same active vent on every peer. Reconnecting guests recover missing cells without repeating the impact.
* In training, throw a sword or axe across the lane with F. Compare a brief press with a full wind-up. Heavier loads relative to the fighter’s carrying strength slow the release and shorten the flat part of the flight. The impact uses the mass and relative speed of the travelling equipment, independent of the spin. Spears and props keep their existing motion.
* In the lair, test a high shot after each layer of a marked rock falls. The remaining base still blocks a low shot until its last layer breaks.

## Saves and rollback

The experiment reads an existing profile into `user://campaign_evolution_v1.json` on first use. The demo uses a separate file. Existing runs retain their rules. Use a separate OS profile or XDG data directory to try a fresh game alongside an ongoing one. A solo report interrupted before Continue is available on resuming the campaign. In co-op, reopen the last unread report from the same party in the lobby. This view never pays the result again. A terminal loss can be read while connected. A newly started campaign does not inherit an old report. Host and guest result writes use temporary files, verification and backups. A small host outbox can recover unconfirmed guest win receipts for the same party and revision. It holds 32 pending entries. Guests remember 64 paid IDs. This is bounded recovery, not a permanent account service.

Return to the original checkout to resume the original save. The choice **Original rules** on the experimental branch keeps the shared giant and boss updates. Use `325ca00` for the exact pre-campaign reference. Avoid copying experimental saves back over an original profile.

## Testing

The [review team](dev/roles/README.md) covers simulation, content, presentation, performance, play and independent review. The permanent court interaction test checks the eight active arenas and the retired temple, including loose props, cover, collision and routes after destruction. When changing a chunk model, run `godot --headless --path . --script res://tools/bake_map_hulls.gd` after importing the model. If the geometry hash differs at runtime the game rebuilds that piece's collision shape.

```sh
godot --headless --path . --import
godot --headless --fixed-fps 120 --path . -- --test test_campaign_,test_evolution_,test_arena_handshake,test_gate_,test_boss_,test_loc.gd,test_contact_lifetime,test_disarmed_giants,test_court_safety,test_story_wall,test_tactical_injuries,test_mammoth_gore,test_monster_art_variants
python3 tools/campaign_agent.py --critic --bouts 13 --court twilight_forest --rules evolution --pilots fast --first-seed 3 --seconds 27 --run /tmp/forest.log
NET_MAP_EVOLUTION=1 NET_MAP_RECOVER=1 NET_LAG=80 NET_LOSS=2 sh tools/net_map_check.sh temple
COURT_ONLY=temple,marsh sh tools/court_gallery.sh
COURT_MATCHES=1 sh tools/court_gallery.sh
COURT_GATES=1 sh tools/court_gallery.sh
COURT_BACKDROPS=1 sh tools/court_gallery.sh
BENCH_ARENA=ruined_temple BENCH_COLLAPSE=1 sh tools/host_bench.sh
BENCH_ARENA=twilight_forest BENCH_COLLAPSE=1 sh tools/render_load.sh
E2E=full sh run_tests.sh
```

The gallery creates a fresh temporary output folder and prints its location. It uses Godot Compatibility and needs a display or xvfb-run. Omit COURT_ONLY to include the Colosseum, the original Temple Court and all five new environments plus the legacy ruined sanctuary. The two views are matched for comparing scale and surface detail. The scenery-only pass uses Low at 960 × 540. For character review, use COURT_MATCHES=1 to capture the real stage 25 and stage 9 alternate encounters with the gameplay camera at 1280 × 720 on High. This pass checks for the native core, smooth geometry and detailed fighters and refuses coarse fallbacks. COURT_GATES=1 captures all six gate offers on High at 1600 × 900. Add GATE_STAGES=9,41 to inspect just those stages. It verifies the stage, background, and selected actors. The capture skips the first-frame fade once the bars are open. Low without an explicit Characters selection uses the older Strong model. Use COURT_BACKDROPS=1 to recreate the 880 × 704 photographs for the Gate without any actors. Check the framing before copying the resulting JPEGs to `art/courts/` and reimporting. This includes the legacy ruined temple for existing offers. All passes use Compatibility for software rendering, so Forward+ effects such as volumetric fog are absent.

For debug builds, use a comma-separated value such as `VA_EVOLUTION_OFF=ai,terrain godot --path .`. The available names are `models`, `ai`, `injuries`, `waves`, `ring`, `skills`, `arenas`, `terrain`, `audio`, `presentation` and `story`. Debug launches with these switches write an isolated profile. Local gameplay overrides are ignored in multiplayer. See [campaign pilots](../tools/campaign_agent.md) for comparisons and definitions. Before release, inspect engine output as well as test totals, check the mammoth counter and loss of tusks, profile on target hardware and play with human participants.
