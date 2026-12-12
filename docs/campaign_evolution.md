# Campaign Evolution playtest

This experiment starts on the `codex/campaign-evolution` branch from `main` at `8e4855d`, with giant balance at `8a70fce` and the prepared boss changes restored at `325ca00`. Use Godot 4.7.2 and the bundled native extension. Import `project.godot`, then run the main scene.

## Trying a run

1. Choose **Begin the campaign**. Select **Evolution** and **Legionary** to retain checkpoints. Ironman still starts a new run after a loss. A host chooses the rules for a new party in the lobby. Invitees need the same version, edition, protocol and arena data.
2. In the yard, look at the upcoming boss and try the optional coach lesson. At the gate, compare opponents, pay and terrain. Each chapter keeps all eight distinct encounters. Slots four and eight are bosses, and the last two encounters of the boss roster are the Hydra and the Dragon.
3. Watch for formations, an interrupted heal, a flanking attacker or a slower opponent after injury. The second wave follows its actual encounter id. Of 32 second waves, 18 retain the original opening, eight respond to a wounded first wave and six arrive in sequence.
4. At slots 49 and 53 the first regular card can offer the centre challenge. Use its checkbox, C or the top gamepad face button. Everyone entering a party must agree within ten seconds. Holding the 3.5 m ring for 12 of the first 20 seconds pays an additional 15% of base pay upon victory. Earlier wins require 60% of the time actually fought. Ignoring it never changes victory.
5. Return to the coach after a boss to choose a reward. Four preferences guide the draw. Twelve skills have two ranks, with equipped slots at boss wins one, two and four. Earned, unchosen rewards wait in the profile. The trophy wall and loss reports support rematches and practice.
6. Compare the six new settings. They include forest trees, temple columns, shallow water, ice, vents and a choice of courts for the Dragon. Environmental effects change mobility and cover. Terrain itself inflicts no anatomical damage.
7. Under graphics, switch **Enhanced creature details** independently of the original character quality setting. The Nemean Lion has a sand-coloured coat, dark brown mane and a light muzzle. Sculpt cells still attach to the physical parent voxels. Sound, music, warnings and the first boss introductions can be evaluated separately.

## Saves and rollback

The experiment reads an existing profile into `user://campaign_evolution_v1.json` on first use. The demo uses a separate file. Existing runs retain their rules. Use a separate OS profile or XDG data directory to try a fresh game alongside an ongoing one. A solo report interrupted before Continue is available on resuming the campaign. Host and guest result writes use temporary files, verification and backups. A small host outbox can recover unconfirmed guest win receipts for the same party and revision. It holds 32 pending entries. Guests remember 64 paid IDs. This is bounded recovery, not a permanent account service.

Return to the original checkout to resume the original save. The choice **Original rules** on the experimental branch keeps the shared giant and boss updates. Use `325ca00` for the exact pre-campaign reference. Avoid copying experimental saves back over an original profile.

## Testing

```sh
godot --headless --path . --import
godot --headless --fixed-fps 120 --path . -- --test test_campaign_,test_evolution_,test_arena_handshake,test_gate_,test_boss_,test_loc.gd
BENCH_ARENA=ruined_temple BENCH_COLLAPSE=1 sh tools/host_bench.sh
BENCH_ARENA=twilight_forest BENCH_COLLAPSE=1 sh tools/render_load.sh
E2E=full sh run_tests.sh
```

For debug builds, use a comma-separated value such as `VA_EVOLUTION_OFF=ai,terrain godot --path .`. The available names are `models`, `ai`, `injuries`, `waves`, `ring`, `skills`, `arenas`, `terrain`, `audio`, `presentation` and `story`. Debug launches with these switches write an isolated profile. Local gameplay overrides are ignored in multiplayer. See [campaign pilots](../tools/campaign_agent.md) for comparisons and definitions. Before release, inspect engine output as well as test totals, check the known mammoth contact failure, profile on target hardware and play with human participants.
