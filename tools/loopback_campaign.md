# Campaign delivery over localhost

Run from an imported Linux checkout with Godot 4.7.2 and GNU timeout.

```sh
sh tools/loopback_campaign.sh
WRECKSMITH_LEDGER=1 NET_PORT=28727 sh tools/loopback_campaign.sh
```

Two independent Godot processes use the real lobby, yard, gate, match, receipt handler and save files. The host binds 127.0.0.1 using the existing gate test's ENet listener with DTLS. Shared files synchronize test readiness only. Each process has disposable XDG directories. The script leaves the logs in the printed temporary directory and removes the two profiles. Set GODOT to the binary path if needed.

Both gladiators have the same display name and start the test with 150 coins each. The guest must see the host's stage-four boss card. The test checks persistent player identity across entry, then scripts four guest shoves, a guest kill, a win and a base reward of 20. It verifies the first delivery, replays the same receipt and requires two acknowledgements, an empty host queue and a single credit on disk. The host should finish with 170 coins and 35 reputation, the guest with 195 and 54. In journal mode the guest must also record stage 4 and lap 1.

Both peers must report a passing result and the wrapper must exit zero. An engine error after a passing line fails the test. The default uses the game's peer timeout. When diagnosing an overloaded test machine, LOOPBACK_SLOW=1 increases only the probe's peer timeout. Report this setting alongside results. A successful local test does not measure internet latency, Steam matchmaking, combat balance or human play.
