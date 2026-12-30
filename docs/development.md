# Development

Open the project in Godot 4.8 with the Compatibility renderer. F5 loads `scenes/main.tscn`, which instances `scenes/sunset_quay.tscn`. The road and two preview karts are visible in the editor. The menu, HUD and player selection run only during play.

## Edit Sunset Quay

1. In FileSystem, open `scenes/sunset_quay.tscn` directly. Select the **SunsetQuay** root (a Path3D). The 3D toolbar now includes path editing tools. If Godot asks to reload externally changed files, save any unrelated work first.
2. Switch to top view with **Numpad 7** or the viewport view menu. Zoom out until you see the loop. If fog obscures the track, turn off **View Environment** in the viewport, not in the saved environment.
3. Choose the path's point editing tool. Drag an existing point a few meters in the X/Z plane. Adjust the tangent handles to soften the bend. Do not move the whole Path3D node. Ctrl+Z undoes an edit.
4. Keep **Closed** enabled, leave at least three distinct points and retain the external `scenes/sunset_quay.tres` resource. Do not use Make Unique: the headless server reads that same file. Keep bends broad enough for the 16-meter road and avoid intersections. The kart camera and handling assume a mostly flat course.
5. The first point anchors the start. The road, rails, finish, preview karts, pads, islands and signs follow the curve. The pads use fractions of lap length, not fixed world coordinates. Leave room for the scenery outside bends.
6. Save with **Ctrl+S**. Press **F5**, then **P** to drive the change. F6 on the circuit alone does not load the game menu. Stop and rerun [the Python launcher](deployment.md) after saving for Web play, then refresh both browsers.

The `@tool` script `scripts/circuit.gd` listens to `curve_changed` and replaces the generated mesh instead of saving a second copy of the road. The server loads only the Curve3D through `scripts/race.gd`; it does not need the rendered scene.

## Follow one input

1. `scripts/hud.gd` handles the pilot selector, invite keypad, menu, minimap and race HUD. `scripts/main.gd` reads keyboard, Xbox or touch input as steering, signed throttle and a turbo request.
2. In practice, the client calls `tick` in `scripts/race.gd` directly. Online, it requests a private or quick room and sends changes at up to 30 Hz with a heartbeat every two seconds. See the [wire contract](../server/README.md#websocket-contract).
3. The server owns an independent simulation per room. It applies the last axes each physics tick and consumes turbo once. It normally sends 20 snapshots per second, plus a final state immediately on finish.
4. `scripts/circuit.gd` converts distance and lateral offset into a 3D pose. It estimates up to 75 ms of visual travel between snapshots and smooths the pose; this never changes server positions, pickups or results. The HUD uses the authoritative race state.

For the browser, 3D resolution is capped independently from the HUD on high-DPI screens. The road shader replaces separate lane-mark geometry. Repeated scenery uses instanced meshes and the opaque depth prepass is disabled to avoid submitting the same lightweight scene twice. To compare draw counts, run the same Web export at 1280 x 720, start Kiro in Practice, wait for the countdown and count WebGL draws per frame before moving. Draw counts are not a frame-rate guarantee on different GPUs.

## Verification

From the project root:

```powershell
$godot = 'C:\Godot\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --import
& $godot --headless --script res://tools/verify_race.gd
```

The check covers terrain rebuilding, kart motion, gamepad and keypad navigation, input encoding, snapshot round trips, simulated multi-touch, turbo recharge, a complete race and close finishes. With the [local server](deployment.md) running, run `& $godot --headless --script res://tools/verify_room.gd` separately. It exercises concurrent private and quick lobbies, retired and full codes, client departure and synchronized movement. The remote smoke test with an explicit WebSocket URL creates its own private room instead of entering public matchmaking.

For a manual test, create a lobby in one browser and enter its code on a second device. Confirm both pilots agree on the winner. Repeat with a physical controller and phone before release.
