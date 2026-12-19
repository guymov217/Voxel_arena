# WRECKSMITH rendered 8 vs 8 check

Run from an imported checkout with Godot 4.7.2 and the project's native VoxelCore binary. The Windows shortcut is `tools/party_bench.bat`. It accepts a Godot executable dropped onto the file or the GODOT environment variable. The log, first frame and last frame go to `build/party-bench/`. Copy them out before running it again. The game may show only the HUD or a dark window while the fighters enter.

For an equivalent command on a Linux desktop with Vulkan, run from the project root.

```sh
export PARTY_OUT="$PWD/build/party-bench"
mkdir -p "$PARTY_OUT"
godot --path . --rendering-method forward_plus --rendering-driver vulkan \
  --resolution 1280x720 --fixed-fps 60 --audio-driver Dummy \
  --disable-vsync --disable-render-loop --log-file "$PARTY_OUT/run.log" \
  -- --probe perf_party --keep-window
```

## What the run covers

* A local Endless host, eight active player slots (one local and seven remote) driven by seeded control scripts, plus eight enemies. The scripts refresh inputs at 30 Hz, with position and combat simulated at 120 Hz. The remote seats use local inputs, so the test excludes live packet handling, network jitter and remote clients.
* The probe uses the same first wave, player weapons and 3 + 5 arrival schedule as the second recorded load test. It removes the 330-tick measurement interval between groups so the first enemies survive until all eight have joined. The enemies enter at ticks 255, 285, 315, 368, 444, 474, 504 and 534 even if the normal CPU budget would delay them. This applies only to the benchmark. It measures the full encounter after admission and excludes construction and shader warmup from the timing window.
* The Colosseum, game camera, HUD, High, smooth human bodies, voxel shading, MSAA 4x, 4096 directional shadows and the Forward+ renderer. Audio uses the dummy output. The viewport skips 3D during setup. The probe restores it and enables the draw loop before warmup.
* Two physics ticks per displayed frame are deliberate. The engine's fixed clock sets the amount of work and cannot measure real FPS. RESULT uses elapsed wall time over completed frames, including one final image readback to drain the graphics queue. PNG encoding is outside the sample. FRAME shows the intervals between post-draw signals before that final drain. On a pipelined device these intervals are submission timings and can differ from individual screen presentation intervals.
* PARTY_FRAMES defaults to 48 and PARTY_WARMUP defaults to 2. For the short software-rendered check set PARTY_FRAMES=6 and PARTY_SYNC=1 on both builds. This mode also includes a synchronous viewport readback for every timed frame. It retains only completed 8 vs 8 frames up to the first casualty. With normal pipelining the run fails if anyone dies before the end. Reduce PARTY_FRAMES in that case. Use identical settings, executable, device and driver, repeat in alternating order and compare both scenes at matching ticks. Check the PARTY line for the adapter, window size, physics rate and `native=true`. An exported build and an editor binary can have different costs.

At 60 FPS the whole frame has 16.67 ms. Inspect the elapsed time, average throughput, p95, worst interval and over-budget count together. A short run can reveal a large miss. Establishing stable play also requires a longer uncapped game on the target GPU with live peers and additional waves.

For a combat regression test use the existing `tests/replay_dump.gd` probe. Compare only the REPLAY lines from both builds. They fingerprint body and weapon transforms, part health and surviving voxel counts once per simulated second.


## Checking a performance build

Use the native binary from the same revision as the scripts. To check dispatch and compare motion and geometry against their reference paths, run these checks in the imported checkout.

```sh
godot --headless --path . --fixed-fps 120 -- --test test_native,test_arm_drive_cache,test_fine_head,test_fine_body,test_seat_culling,test_arena_look
python3 tools/test_package.py LinuxRuntime
```

The VoxelCore line should report drive API 6 with direct arm input and ground impulse enabled. API 5 runs the previous hand packet and uses the script for walking. A `native=true` line in the frame log alone confirms only that some version of the extension loaded.

The seat test counts triangles across the complete near crowd, including sections the camera may cull. Use the frame log for the actual scene. Compare the draw calls as well as the triangle counts because splitting a section into accessory groups costs additional draws. Check the number of hits at READY and the final SIGNATURE before interpreting differences between screenshots. Contact order can diverge during a live fight even with a fixed starting seed.
