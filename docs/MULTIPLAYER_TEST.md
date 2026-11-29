# Trying multiplayer on one computer

No command line. Once, then a double-click each time. Two ways, and the first is the one to start with:

- **`multiplayer_e2e.bat`**: the game plays all of multiplayer by itself and tells you what worked.
- **`multiplayer_test.bat`**: you play it, in two windows, and look at what you like.

## Once

1. Download **Godot 4.7.2** (Windows, 64-bit, the plain build, not .NET) from
   https://godotengine.org/download/windows/ and unzip it. You get a file called
   `Godot_v4.7.2-stable_win64.exe` (and, beside it, `..._win64_console.exe`: with that one the check shows each
   line as it passes).
2. Put that file **in the game's folder**, next to `project.godot` and `multiplayer_test.bat`.
   (Downloads or the Desktop also work; the script looks there too.) An older Godot, such as
   4.4.1, is refused: the game is made for 4.7.

That is all. The first run imports the project by itself (a minute or two).

## The automatic check: all of multiplayer, played by itself

Double-click **`multiplayer_e2e.bat`** (Linux: `sh tools/mp_e2e.sh`). Three games of this project open, **a host and
two friends**, and play a whole evening of multiplayer **through the game's own screens and buttons**, one step after
another. Each step is checked on the side that does it and on the side that sees it, and every check is shown as it passes
or fails. At the end the whole list is written to **`e2e_report.txt`** in the game's folder: each line is a ✔ or ✘ and
what it was.

| Choice | What it does |
|---|---|
| 1 | All of it in three windows you can watch (about 6 minutes). Leave them alone. |
| 2 | The short version: leaves out the tournament and the single modes (about 3 minutes). |
| 3 | Like 1, over a pretend poor connection (120 ms, 3% of the messages lost). |
| 4 | The same with no windows. |

What it goes through, in order (the report is grouped the same way):

1. **The Multiplayer screen** offers the two kinds of room and a way to host.
2. **The room's lobby.** The host opens an Arena room and lands on its lobby; a friend joins by address and appears on a
   card (name, crown on the host, his connection measured); the friend's own lobby shows the same list and waits; the
   host can mute him, the friend can mute the host but not remove him. The friend is told it is an Arena room: the
   sandbox, money no object, and **neither campaign purse is touched** (150 and 77, checked to the end).
3. **The yard.** The host presses *Enter the yard*; both stand in it and see each other. The friend buys an axe at the smith
   and it reaches the host. The pause menu's door to the room lists the friends, with *Remove* and the way on to the gate.
4. **Free for all with rounds and bots.** From the card at the gate, three rounds with two bots; the score carries from
   round to round; when it is decided everyone is back in the yard.
5. **Red vs Blue.** The circles on the sand; the host cannot begin while one is out of them; the friend stands in the
   other circle; the fight begins with each on the team of his circle.
6. **The tournament**, then **each other fight of the Arena** (duel, king of the arena, monster hunt, king of
   the hill, last limb standing), each begun from its card, drawn on both screens, and ended by the host calling everyone
   back to the yard from the pause menu.
7. **A third friend comes late** while the yard is up: he walks in, and the lobby lists three.
8. **The endless arena with three**: each wave beaten holds out rewards to each of them, each picks on his own screen
   (the friends from the cards, the host from his), and the next wave comes when all have picked.
9. **Removing a friend.** *Remove* asks twice; he is told, lands at the Multiplayer screen, and cannot come back in.
10. **Closing the room**: the friend is told the host left and is himself again; then **a campaign room**: a gladiator of
    the run's own for each (the stick, a purse of 150 of his own, the single campaign's 150 and 77 untouched), the lobby
    offers *Begin the campaign* (into the yard, as alone) and how death is dealt with, and a row of the host's campaigns (a
    card for each group of friends he plays with, and a plus): the plus opens a campaign for another group and the friend is
    told which run it is (a new man there), the first card opens the first again and the friend has his gladiator of it as he
    left it (his purse of 175); then the co-op bout is played and won, each purse grows by the bout's pay, and the forearm the
    friend lost in it is kept in his own save.

If something fails the report says what it saw. The games' own logs are in the game's data folder, `e2e` (Windows:
`%APPDATA%\Godot\app_userdata\WRECKSMITH\e2e`, Linux: `~/.local/share/godot/app_userdata/WRECKSMITH/e2e`).
The check never touches your own save: tests play on a save of their own.

## By hand: two windows, played by you

Double-click **`multiplayer_test.bat`**. It finds Godot and asks:

| Key | What opens |
|---|---|
| 1 | An **Arena** room: a host window and a guest window, both yours. Alt+Tab between them. |
| 2 | An Arena room with a bot as the friend: a real online bout with one pair of hands. |
| 3 | Like 2, with a pretend poor connection (120 ms delay, 3% packet loss). |
| 4 | A **campaign** room: a host window and a guest window, both yours. |
| 5 | The automatic check above. |

The host's window opens on the **room's lobby**. The guest's window joins it and appears on a card; press **Enter the
yard** (in a campaign room, **Begin bout 1** or **Into the yard**) and the guest walks in. At the gate the host picks
the fight for everyone and after the bout everyone is back in the yard.

### What to look at

- **The lobby.** Each player is a card (a crown on the host, his connection in bars and milliseconds). A dashed ring with
  a + is a free place, and for the host it is a button: it copies the address of this computer for a friend to join by.
  *Mute* is for you alone; *Remove* asks twice and the friend cannot come back until a new room is opened.
  Esc in the yard opens the pause menu: *The room* is the same lobby over the game.
- **Public rooms on one PC, without Steam.** `multiplayer_public_rooms.bat` opens two windows, Aulus and Brutus, with Steam standing in for itself
  (a folder the two share): in Aulus open Multiplayer, give the room a name and press **Public room**; in Brutus open Multiplayer: the room is in
  PUBLIC ROOMS under its name (within ten seconds, or press **Refresh rooms**) and **Join** takes him in. In Aulus's lobby "Who can find this room" takes it
  out of the list (Friends only, Invite only) and back. One room at a time: the two windows share one port.
- **What the lobby adds.** The guest's **I'm ready** turns his card READY and the head counts "2 of 3 ready"; each card says in
  a line what its man carries; a campaign room says "Campaign · bout N · how a fall is dealt with"; the line under the cards
  takes typed words and six quick phrases for everyone. A room opened with a password turns away a wrong one ("Wrong
  password") and lets the right one in; a Steam room may be **Invite only**; the room list can be narrowed and **Quick play**
  joins the fullest open Arena room.
- **A line that drops.** Turn the guest's Wi-Fi off (or pull his cable) for about half a minute and put it back within two
  minutes: when the line is seen to be gone the host's lobby shows his place as a card with a clock ("Connection lost: the
  place is kept", the host may give it up), the guest's window shows "Connection lost" with the time left and tries again by
  itself, and when he is in he has his own place, his own gladiator and (in the yard) one fighter, not two; the host sees
  "NAME is back". A guest who presses **Leave the room**, or a host who closes it, is not waited for or tried for again.
  (A game that was closed or crashed does not come back to its place: the word that gives it is kept in the running game only.)
- Both players are in the yard and see each other walk about; E by a keeper opens his stall in either window.
- **Arena room:** each has a gladiator of his own, money is no object (the purse shows ∞), and the campaign is not touched
  in either window. **Campaign room:** each has a purse of his own (150 to begin), a stick and a whole body, the room takes four,
  and the single campaign's purse is not touched in either window.
- The host walks into the gate and picks a fight; the guest's window follows into it. Rounds and bots are set on the
  fight's own screen. Red vs Blue: each walks into a circle; the host begins when all stand in one.
- In the fight both fighters are drawn in both windows; damage (voxels flying, blood) shows in both; the round ends for both.
- Esc in either window: **Settings** for every player; for the host also **Back to the yard (everyone)** in the middle of a
  bout; **Close the room** / **Leave the room**.
- A guest who joins late walks into the yard; one who closes the game is gone from it within about ten seconds.
- With option 3, the guest's movement should feel a little late but never freeze or jump.

## By hand: one window, with friends who are not there

Double-click **`multiplayer_playtest.bat`** (`sh tools/mp_playtest.sh` elsewhere) for one window, yours, as the host of a room
(an Arena room, a campaign room, or straight into the yard). Top right of the game is a small strip: **+** (F6) a friend comes
in, **−** (F7) the newest says goodbye and goes, **×** (F8) the newest one's connection is cut at once, as a game that
crashes, **~** (F9) the friends who come now come over a poor connection (120 ms, 3% lost).

Each friend is a game of his own with a name, arms and a face of his own (Brutus, Cassia, Decimus...). He joins by your
room's address as a friend's game does and plays: in the yard he wanders, goes up to the stalls and into them, now and then
picks a quarrel with whoever is near (so a stall is the place to stand if you want to be left alone); in a fight a bot plays
his fighter; the endless arena's rewards, the rudis and the forge's ready he answers after a moment's thought. Up to seven.
He does not talk, and he does not forge. Try the room as a host does: bring one in while you are in the lobby, two more
in the yard, send one away in the middle of a bout, cut one off and watch the room find him gone.

## Two real computers on one network

On the host computer double-click `multiplayer_test.bat` and pick 1, then close the guest window
it opened. On the second computer open the game in Godot, go to **Multiplayer**, and join
the address the host's lobby shows on its first free place (or `ipconfig` in a command prompt: IPv4 Address).
If Windows asks about the firewall, allow it. Over the internet the host also
needs port 7777 (UDP) forwarded on the router; Steam lobbies avoid that.

## Before any players: what a computer can host

The host's computer runs the physics of every fighter on the sand; a guest's only draws what
the host sends. So the first question, how big a room a computer can host, needs no network
and no players: double-click **`tools/host_bench.bat`** (Windows; `sh tools/host_bench.sh` on
Linux) on that computer. In about a minute it plays fights of 4, 8, 12 and 16 fighters as fast
as the computer goes and says, for each, the time of a physics step against the 8.3 ms there is
(120 steps a second), and the most fighters it hosts smoothly. A fighter counts whoever is on
the sand: players and enemies.

On the cloud test machine (a 2.8 GHz server core): 4 fighters smooth (6.0 ms), 8 at 10.7 ms,
16 at 22.4 ms. A gaming PC is usually faster per core than that.

A bad connection can be tried on one computer too: `set LAG=150 & set LOSS=3` before
`multiplayer_test.bat` holds every message back 150 ms and loses 3% of them; F3 shows what that
does.

## Over Steam, with real players

Nothing on one computer says how a game goes between homes: only real players over Steam do. So
before the demo goes out:

1. **Steam build.** Upload the build to a private beta branch (docs/DEMO.md) and give the testers
   keys or the branch password. The game needs GodotSteam and the Steam client running: the
   Multiplayer menu then offers **Public room**, **Friends only** and **Invite only**.
2. **Rounds of players.** 2 players first, then 4, then a full room of 8. Each round, a campaign
   bout with enemies and a free-for-all, 10 minutes. Change who hosts: a fast computer, then an
   ordinary one (the host's computer runs the whole fight), and players far apart (another
   country) at least once.
3. **The meter.** Everyone presses **F3** in the room. In the corner:
   - **ping**: the round trip to the host. Green under 80 ms, amber to 150, red over.
   - **host keeps up**: the host's physics steps a second, of 120, and the frames a second it
     draws them in. Steps green from 112; under 95 (red) the host's computer cannot keep up and
     the whole game slows for everyone: fewer players or enemies, or a stronger host. Frames
     green from 45, red under 30. **my game** (guests) says the same of your own window.
   - **snapshots** (guests): about 40 a second, fewer in a full room; **longest wait** under
     90 ms is smooth, over 200 ms is a stutter.
   - **in / out**: KB a second. The host's "out" is his upload: it must stay well under his
     line's upload (1 Mbit/s is 125 KB/s).
4. **What each player says.** Did my fighter answer my mouse at once? Did others move smoothly
   or jump? Did hits land where they looked? Note the time of anything odd.
5. **The record.** While F3 is open the game writes a line a second to `net_log.csv` in its
   data folder (Windows: `%APPDATA%\Godot\app_userdata\WRECKSMITH`, Linux:
   `~/.local/share/godot/app_userdata/WRECKSMITH`). Collect everyone's after the session: the
   numbers at the moments people noted say whether it was the line (ping, waits) or the host
   (steps).

Before that, on one computer: `sh tools/net_load.sh 7` plays a full room of bots over localhost
and says what the host sends and whether it keeps up (README, Load test).

## What a full room needs (8 players)

Measured with `NET_MODE=ffa sh tools/net_load.sh 7` (README, Load test), on a computer about half as fast per core as a
gaming PC:

- **The host's computer does the work.** Every fighter on the sand costs the host about 0.8 ms of each 8.3 ms physics step on
  that reference core: 8 fighters about 8 ms, the 11 of a free-for-all (8 players and 3 bots) about 9-10 ms, so that core held 95-103
  of 120 steps. A core twice as fast hosts them with room to spare. `tools/host_bench.bat` says how many fighters a computer
  hosts, and F3 says in the room whether it keeps up (green from 112 of 120 steps).
- **The host's line:** about 70 KB a second to each guest, 500 KB/s (4 Mbit/s) for 7 guests: an upload of 6 Mbit/s or more.
  A guest needs a tenth of that.
- **A guest's computer** needs little: 25-30% of a core without drawing, snapshots 28 ms apart at the 95th.
- **Nothing stops a guest's game now** when fighters are spawned (a man built in one frame was 130-440 ms, the eleven at the
  start of a free-for-all 1.6-2.4 s): they come in one at a time over the frames, his own man first.

## If everything looks slow (slow motion)

Press **F3** in both windows (the host's and the guest's) and read two lines.

- **host keeps up N/120 steps**: under 100 means the host's world itself is slow, and so is what the guest sees.
  Next to it the frames a second: **red (under 30)** means the host's window draws slowly (two windows on one
  computer, the window behind the other, the first minute after a new build compiling its shaders), and a room
  now lets the game catch up from that (a frame runs up to 12 physics steps, as many as they cost allows, instead
  of the engine's 4); if it is still short, the steps themselves cost too much for the computer (too many fighters:
  `tools/host_bench.bat` says how many it hosts). Close one of the windows, or give the host the stronger computer.
- **my game** (on the guest): the same for the guest's own window; a slow guest is a choppy picture, not a slow game.
- The network is not the usual cause: a guest costs the host about 45 KB a second, a snapshot comes 40 times a second,
  and on one computer the ping is under 10 ms.
- **Two windows on one computer share one graphics card.** In a test video both windows were full screen at 1440p (9 ms
  of graphics card to a frame each): the window in front drew 90 frames a second and the one behind it, the host's, 17;
  the host kept its 120 steps, but it took input and sent the world in bursts every 60 ms, and the guest felt every
  answer late. The game starts full screen unless the player chose otherwise, so the launchers
  (`multiplayer_test.bat`, `tools/mp_local.bat`/`.sh`) now start the windows with `-- --keep-window`: the window stays as
  their `--position`/`--resolution` made it (1100x650, side by side) instead of the saved display mode. Do not maximise
  both; a window at 1100x650 has a fifth of the pixels of one at 1440p.
  A room whose windows are on one computer (the guest joined 127.0.0.1) also lowers the picture by itself, in both
  windows, to 0.7 of the resolution and 60 frames a second at most (the meter says so: "two windows on one computer:
  the picture is lowered"); it comes back when the room closes. A room between two computers is never touched.
- **The meter opens by itself.** With F3 on (the frame rate's meter stays on from the last time), the connection's meter
  now opens as soon as a room is open: no need to press F3 again in the room. In a video the host's numbers
  (frames a second, steps of 120, longest wait between snapshots) are what say whether the host's window was starved.
- **A late snapshot no longer freezes the world.** The guest's bodies go on the way they were going for up to 50 ms,
  easing to a stop, and the next snapshot takes them from there.

Send `net_log.csv` (below) from both windows with the time it looked slow: it has the steps, the frames a second and
the cost of one step (ms) of each side every second.

## If something is wrong

- "Could not find Godot": put `Godot_v4.7.2-stable_win64.exe` next to the .bat, or drag the exe
  onto the black window when asked.
- A black window and a wall of "Identifier not declared" errors: the project was not imported.
  Delete the `.godot` folder inside the game's folder and run the .bat again; it imports first.
- The guest never joins: something else holds port 7777, or an antivirus blocks it. Try again
  after a reboot, or pick 1.
- Send a screenshot of each window's lobby, and `e2e_report.txt` if it was the automatic check; that is enough to tell what happened.

## Steam: one test with a second person

What `run_tests.sh` plays is the game's own Steam code with a stand-in for Steam (README, "What is tested, and what is
not"). What only Steam shows is Valve's real calls, its relay and the invites, so that needs **two Steam accounts at the same
time**: a friend, a relative, or a second PC with another account (one account cannot join its own lobby). About 15
minutes, and it works **before** Valve has approved the app, with the test app id 480 (Spacewar). Nothing here is shown to the
public: with 480 everybody's test lobbies share one list, which is why the game only lists rooms that carry its own tag and
its own build.

**Once, on each PC**

1. Steam is running and signed in (a different account on each PC).
2. The game, one of two ways:
   - **Your PC (the project):** the project folder with Godot, and in it `addons/godotsteam/` (the build from the Asset Store
     carries the multiplayer peer; `PACKAGING.md` says where to get it and when a separate peer is needed). Double-click **`steam_check.bat`**.
   - **The other person's PC (the built game):** copy the folder `dist/steam/content/full/windows/` (or the Linux one). Put a text
     file `steam_appid.txt` containing `480` beside the program, open a Command Prompt in that folder and run
     `WRECKSMITH.exe -- --steam-check` (Linux: `./WRECKSMITH.x86_64 -- --steam-check`).
3. The check opens a window and writes `steam_check.txt` (in the game's user folder). It must say
   **`Steam multiplayer: READY`**, and its live test (a room opened and joined on this PC alone) must have no FAILED line. If it says
   what is missing instead, stop there and send that text.

**The test** (A hosts, B joins)

| # | A | B | You should see |
|---|---|---|---|
| 1 | Multiplayer → type a room name → Public room | | A is in a room; Steam shows A as "In an arena" to friends |
| 2 | | Multiplayer → PUBLIC ROOMS | A's room is listed under its name with 1 player (the list asks again by itself every ten seconds) |
| 2b | In the lobby, "Who can find this room" → Friends only | Refresh rooms | A's room is gone from B's list; back on Public it is there again |
| 3 | | Join it | B appears in A's room; both see each other walk in the yard |
| 4 | Start a bout (the gate) | | both fight; damage and voxels show on both screens; the round ends for both |
| 5 | | Esc → Leave | A sees B go; B lands on the multiplayer screen |
| 6 | **Invite friends (Steam)** | accepts the invite in Steam's overlay | Steam's invite window opens; B lands in A's room |
| 7 | | closes the game; A invites again; B accepts | the game starts by itself and B lands in A's room (`+connect_lobby`) |
| 8 | Esc → Close the room | | B is told the host left; the room is gone from the list |
| 9 | Send me `user://steam_check.txt` and what felt wrong (a hitch, a delay, a voice that stuttered) | same | |

With **different builds** (one PC with an older copy) the room must not be listed for the older one, and an invite must be
refused with "That room runs another version of the game". If both PCs are far apart, note the ping in the F3 meter.

**Before launch**, once more with the real app: upload the build to a private beta branch, install it through Steam on
both PCs, and repeat steps 1 to 8 with no `steam_appid.txt` and no 480 (Steam gives the real id).
