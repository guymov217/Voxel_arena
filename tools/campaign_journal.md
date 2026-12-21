# Campaign wallet study

Obtain each participant's consent before recording. Use one installation or isolated Godot user data directory per participant and version. Keep each player's file separate, including guests. Record the build revision, group code, player code, assigned role, and reasons a player stopped or skipped purchases separately. The game never sends the journal over the network.

Start the game with recording enabled for that process.

```sh
WRECKSMITH_LEDGER=1 godot --path .
```

The regular full game uses a clean, resumable study profile at `user://campaign_evolution_v1_ledger.json` and an append-only file at `user://campaign_ledger.jsonl`. Godot's **Open User Data Folder** command opens the directory. Launch without the variable to return to the regular profile. Demo and experimental trial profiles are isolated. Trials write a JSONL file alongside the corresponding trial profile. Tests, probes and automated friends use session-specific journals. Archive the study files before starting a separate study. Never include a profile in a shared report.

Reconcile a single participant's file with Python 3.

```sh
python3 tools/campaign_journal.py /path/to/campaign_ledger.jsonl > report.json
python3 -B -m unittest discover -s tools -p test_campaign_journal.py
godot --headless --path . -- --test test_campaign_journal,test_market_twice,test_market_view,test_physician_view
```

Each entry identifies the run, party size, network role, stage, lap, attempt and receipt. The session-relative millisecond clock resets at launch. Guests use stage zero until the host announces the next gate. Arena sandbox spending is excluded. Never concatenate participants' files or count identical bout results as separate group wins.

The report groups rows by campaign run and distinguishes cash income, purchase charges, trade-in credits and signed checkpoint adjustments. A delayed purse keeps the original stage. A breakdown appears only where the game's component amounts reconcile to the actual personal payment. Net spending counts every recorded purchase. Retained net spending excludes purchases reversed by checkpoint restoration. The value is unknown if a required checkpoint was outside the recording. The `pre_dragon` array captures the wallet on each stage 64 departure before the victory reward.

The first visit to a stage records a conservative estimate for standing and making a legal strike. A usable arm, including a bare fist or fixed weapon, or a kick with two sound legs can suffice. The estimator explores current physician offers and peg upgrades on copies of the body. It never sells personal gear. Complicated scar movement, ambiguous attacks and searches exceeding 48 distinct states stay unmeasured. Separate full care and repair quotes are prospective amounts. An unaffordable preferred upgrade, a voluntary choice to save and an inability to fight are different observations.

Stop analysis if the tool reports duplicate receipts, a failed save, an unbalanced wallet or a purchase without its matching inventory update. Check the original game log for journal write failures as a truncated file may end at a valid receipt. Receipts do not prove physical delivery of every armour or weapon change. Verify disputed equipment against the saved game locally before using that run. Keep incomplete runs visible when reporting coverage.
