# Phase 7A — Live lobby UI

Reference: shadis_hp scripts/ezlibs-custom/tournaments.lua, TourneyUX lobby
rows, menu_rows_signature and refresh_tournament_menu_view; menuAPI Type 1.
Copied menu1.png (142x126) from shadis_hp assets/ui/menuAPI, original Git blob
b777562e89a48e2827d9d9d707214fb768011100. No WCity dependencies imported.

Talk to the same lobby Prog once. Four roster slots plus action rows, live
HOST/READY/WAIT status, current round count, host/start/cancel or join/ready/
leave/exit. Host starts ready; guest starts not ready. Default 15 rounds;
select ROUNDS to cycle 15 -> 25 -> 10 -> 15. Exit/Cancel closes the UI without
withdrawing, so players can reopen while waiting. Leave/cancel lobby asks
a custom NO/YES confirmation (NO initially selected). Host disconnect
passes host to earliest remaining member. Start requires minimum count,
everyone ready and free; open lobby menus are allowed, other widgets and
confirmation submenus are not. Start closes all live lobby views, maintains
participant locks until transfer, unlocks nonparticipants. If table is in
use the lobby menu reports it and has Exit. No new tables or spectator mode.
Names use existing ASCII uppercase font and max 16 characters.

Changes only redraw affected visible rows and preserve selected row ID when
possible. Synchronous live actions keep the panel and atlas allocated;
tick refresh compares signatures and sends no sprite updates when unchanged.
No os.clock. Existing compact gameplay menus unchanged in layout.
Config.use_custom_menus=false retains old native lobby behavior.

## Engine checks
- Empty table: Host Game/Exit. Host once, stay in menu, see own name and HOST.
- Second client sees roster, Join, toggles ready; host sees changes immediately.
- Host changes length; guests see it; 10/15/25 cycle.
- Start disabled with unready guest or insufficient players. Solo dev allowed
  as before. Four players full; fifth sees full, cannot join.
- Exit then talk again retains registration/ready status.
- Leave and cancel lobby NO/YES, guest disconnect, host disconnect/reassignment.
- Host starts while other members still viewing lobby; no leftover sprites,
  no stuck input locks. Nonparticipants' lobby closes and unlocks.
- Start blocked while guest is in leave confirmation or other widget.
- No idle redraw or spinner spam; names/status fit; cursor skips info rows.
- Game returns normally; play another game; previous chip/trade menus unchanged.
- Standalone lua reference/menu_test.lua and reference/lobby_view_test.lua.

## Panel switching correction

Engine feedback: compact menus (including YOUR TURN and cancel lobby) can
display the tall background after the lobby. Both PNGs are distinct and
layout selection was already correct, but both used the same native sprite
and object ID with different texture paths. Use panel_large and panel_small
IDs instead, without changing existing layout dimensions. This avoids
cross-texture ID reuse; the precise client caching behavior is not yet
confirmed. Retest large lobby -> short cancel/leave confirmation -> large
lobby -> short YOUR TURN, as well as property and chip menus. Both panels
must be erased/deallocated when closed. No lobby or gameplay rule changes.
