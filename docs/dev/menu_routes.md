# Shared menu routes

The dispatcher lives in `scripts/ui/menu.gd`. A new way to reach an existing
page should call its builder and provide the appropriate return action. Keep
prices, save keys, permissions and host decisions in the calling context.

Use text for actions, including a visible selection state. Reserve images
for what players are choosing, such as arena views, their actual designs
or the fitted fighter. Keep control affordances such as keyboard hints,
material samples, sliders and checkboxes. The HUD and intro are separate.

Use `Thumbs.preview_weapon`, `preview_item` or `preview_prosthetic` beside
a concrete item. Pass the actual design, including current wear when selling
a held item. Names are not unique. The shared studio queues requests when
rows enter the scene tree, caches the results and drops stale requests.
Use `Thumbs.weapon_choices` for native hand selectors. Leave empty hands
and services without a picture.

`preview` in `armour_stats.gd` uses stock meshes rendered for the current build.
Use the live fitting for damaged or custom pieces. When the stock or body
meshes change, regenerate the sheets using `tests/armour_catalogue.gd`
and reimport them. The catalogue keys must match the armour IDs.

| Entry points | Shared view and state |
| --- | --- |
| Home, continue, new save | `home_screen.gd` uses one campaign action. The caller resolves the first choice, unread report or yard. |
| Your gladiator | `portrait_page.gd` owns the appearance groups. The same fighter is shown at two camera distances. |
| Training, equipment, advanced options | `training_screen.gd` keeps one arena choice for the cards and the selector. Both hands use `MenuPage.HandSlot` and `MenuPage.show_hand`, also used by the Arena kit. The numbered bag uses `Menu._bag_picker`. |
| Training designs, armour and Forge | `return_to_training_gear` opens the existing equipment drawer and restores the bag offset. Designs read the same gallery as the editor, with slot assignment instead of library management. |
| Arena, room host, fight setup | `arena_screens.gd` builds accessible groups and mode settings from the current rules. `arena_loadout.gd` handles ordinary and endless kits, timed setup and the contest. `bracket_view.gd` renders preview and live brackets. |
| Training and Arena armour | Both use `training_armour.gd`. Their selected pieces and return screens stay separate. `armour_stats.gd` also supplies the smith. Protection refers to one intact plate. Load includes both hands. |
| Smith, trader, physician, trainer | Each stall reuses `StationKit.shop_head` and the caller's existing exit. The smith uses one sale sheet. The physician also appears between bouts. |
| Campaign and co-op | `MenuPage.campaign_rules` builds the same rules selector in both places. The lobby commits at host entry, the solo form at confirmation. `GateScreen` presents choices, boss previews and votes. A separate demo fallback handles the cap. |
| Skills, missions and trophies | `EvolutionCoach` handles choices, swaps, reserves and preference. The yard lesson has its own eligibility check. Both trophy entrances open `StoryWall`. |
| Results, awards and endings | `bout_summary.gd` presents the result and opens `ReportScreen` on demand. Training and reports use the same practice controls. Solo and group scrolls use shared rows. The Rudis vote, full ending and demo ending have different actions. |
| Multiplayer, reconnect and friends | `RoomBrowser` owns discovery and reconnect. `LobbyScreen` owns seats, invites, chat, saves and the in-game roster. Host and guest actions follow the room role. |
| Settings, controls, credits, pause | Home and pause use the same routes. `settings_page.gd` supplies pickers, bindings and licences. Sound and accessibility share the signal controls. Graphics and accessibility share scale. `pause_sheet.gd` follows the current match. |

## Forge

All six entry points call `_forge_editor` and mount through `_mount_editor`.
The layout, shortcuts, undo history within an editing session, design
library, prompts and focus view are provided by the editor. A local trial
returns to that instance. A forced room transition discards an unsubmitted
draft. A contest timeout takes a valid draft under the contest rules.

| Entry | Context and return |
| --- | --- |
| Main menu or guided lesson | Workshop, main menu |
| Smith reshape | Paid, smith |
| Smith blank design | Paid, smith, sale sheet if a hand is required |
| Training hand | Free, equipment drawer |
| Arena hand | Free, Arena kit |
| Forge and Fight | Timed contest, current phase |

Use the existing feature flags for internal options. The manual plate editor,
its timed phase, Circus and the experimental body selector remain gated.

## Verification

Run `sh tools/menu_parity.sh /tmp/before.json` on the previous revision,
then `sh tools/menu_parity.sh /tmp/after.json /tmp/before.json` on the new one.
This checks visible actions and data mappings across tabs. Additional Godot
tests exercise input, return destinations, editor and shop state.

```sh
godot --headless --path . --fixed-fps 120 -- --test test_shared_menus.gd,test_menu_art.gd,test_forge_workspace.gd,test_armour_stats.gd,test_menu_pages.gd,test_settings_view.gd,test_online_view.gd,test_campaign_presentation.gd,test_arena_screens.gd
```

Repeat with `MENU_COMPACT=1` to exercise 1067×600. The default is 1600×900.
Both sizes can use the same reference file. The selection comparison
recognises each of the six old movement tooltips and the two renamed
transformation lists individually. A missing direction still fails.

For a local multiplayer check, run the following from the project root.

```sh
godot --headless --path . -- --probe e2e_run --yard-only
```

This starts three game processes on loopback with staged character builds.
The host creates a room, a guest enters with the host, and a second guest
joins the live yard. The checks cover the lobby controls and the resident
roster on each guest. The runner writes `e2e_report.txt`. Steam discovery
and remote connections need separate testing.
