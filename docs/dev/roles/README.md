# Voxel Arena review team

The twelve [Codex role files](../../../.codex/agents/) adapt the team structure of the owner's other game. Each file is a reusable brief with its own remit. Project agents are available to clients that discover project roles in a trusted checkout. Other clients can use the same files as task briefs. A role definition does not start an agent or schedule background work.

| Role | Main question | Evidence |
| --- | --- | --- |
| [lead](../../../.codex/agents/lead.toml) | What build are we approving for the stated scope? | Commit, coverage matrix, risks and unresolved findings |
| [core](../../../.codex/agents/core.toml) | Are gameplay, saves and replication correct? | Matched trials and state transitions |
| [content](../../../.codex/agents/content.toml) | Is the promised content reachable and localized? | Route, encounter ids and text keys |
| [view](../../../.codex/agents/view.toml) | Can the player read and operate it? | Resolution, input steps and screenshots |
| [art](../../../.codex/agents/art.toml) | Do the detailed models and arenas hold up in the engine? | Native model check and matched views |
| [audio](../../../.codex/agents/audio.toml) | Is the right sound played at the right time? | Event, level, sample or listening notes |
| [optimizer](../../../.codex/agents/optimizer.toml) | Where does each change spend time and memory? | Per-file review, matched cold and warm runs, frame stalls and teardown checks |
| [tester](../../../.codex/agents/tester.toml) | Does the build import, run and recover? | Reproducible commands, logs and failures |
| [playtester](../../../.codex/agents/playtester.toml) | What does a player understand, enjoy or miss? | First-play diary, path, choices and stopping point |
| [reviewer](../../../.codex/agents/reviewer.toml) | What can break outside the happy path? | Independent review and focused reproductions |
| [art_director](../../../.codex/agents/art_director.toml) | Do visual and audio choices work together? | Independent comparison at game distance and in detail |
| [animation_reviewer](../../../.codex/agents/animation_reviewer.toml) | Does the response match what the player sees? | Timed sequences and interaction evidence |

## Run a review

Give the lead a base revision, a candidate, the requested change and any constraints. Assign independent reviews to people or agents who did not make the changes being reviewed. For blind play, give a fresh player only the game and how to launch it. Keep the results of this session separate from a guided coverage pass.

From an imported checkout, run the automated support checks with Python 3.11 or newer and Godot 4.7.2.

```sh
python3 tools/agent_review.py --list
python3 tools/agent_review.py --output /tmp/voxel-review
python3 tools/agent_review.py --role view --output /tmp/voxel-view
python3 tools/agent_review.py --role optimizer --output /tmp/voxel-optimizer
```

The tool deduplicates the selected Godot suites, isolates the test profile and records a manifest beside the raw log. It never starts an AI session. A populated role list and passing checks do not replace independent observations. See [campaign playtesting](../../campaign_evolution.md) for live captures, networking and play styles.

For each role record build, environment, scenario, actual inputs or seed, expected result, observed result, status, evidence and limits. Use separate statuses for observed, automated, reproduced failure, unavailable and untested. Classify defects by impact, send them back to the author, then check the same input again on the fixed build. Keep human judgments separate from synthetic trials.

## Performance review

Give the optimizer both revisions and the full diff. Use the same renderer, settings and seed in both builds. Launch Training on each changed map and spawn the same opponent twice. Record the first frame with controls, the longest frame and any costs deferred to later frames. Leave during loading and repeat to check cancellation and retained memory. For repeatable CPU samples use `godot --headless --fixed-fps 120 --path . -- --probe coldwarm_probe` and `sh tools/frame_load.sh 8 walk 6` in an isolated checkout. Capture frame times separately on a real display. The optimizer suites cover correctness and lifecycle. They do not enforce hardware-specific timing thresholds.
