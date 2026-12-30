# Development

Open the project in Godot 4.8 with the Compatibility renderer. F5 loads `scenes/main.tscn`, which instances `scenes/sunset_quay.tscn`. The road and two preview karts are visible in the editor. The menu, HUD and player selection run only during play.

## Edit Sunset Quay

1. In FileSystem, open `scenes/sunset_quay.tscn` directly. Select the **SunsetQuay** root (a Path3D). The 3D toolbar now includes path editing tools. If Godot asks to reload externally changed files, save any unrelated work first.
2. Switch to top view with **Numpad 7** or the viewport view menu. Zoom out until you see the loop. If fog obscures the track, turn off **View Environment** in the viewport, not in the saved environment.
3. Choose the path's point editing tool. Drag an existing point a few meters in the X/Z plane. Adjust the tangent handles to soften the bend. Do not move the whole Path3D node. Ctrl+Z undoes an edit.
4. Keep **Closed** enabled, leave at least three distinct points and retain the external `scenes/sunset_quay.tres` resource. Do not use Make Unique: the headless server reads that same file. Keep bends broad enough for the 16-meter road and avoid intersections. The kart camera and handling assume a mostly flat course.
5. The first point anchors the start. The road, rails, finish, preview karts and pads follow the curve. The pads use fractions of lap length, not fixed world coordinates.
6. Save with **Ctrl+S**. Press **F5**, then **P** to drive the change. F6 on the circuit alone does not load the game menu. Stop and rerun [the Python launcher](deployment.md) after saving for Web play, then refresh both browsers.

The `@tool` script `scripts/circuit.gd` listens to `curve_changed` and replaces the generated mesh instead of saving a second copy of the road. The server loads only the Curve3D through `scripts/race.gd`; it does not need the rendered scene.

## Follow one input

1. `scripts/main.gd` reads the keyboard, Xbox controller or individual touch IDs. They all become the same three values: steering, signed throttle and a turbo request.
2. In practice, the client calls `tick` in `scripts/race.gd` directly. Online, the client sends `[pilot, steering, throttle, turbo]` as JSON over WebSocket at up to 30 Hz. The browser never sends a position or a winner.
3. `server/server.gd` runs under Godot without a window. It assigns slots, locks each pilot on first input and runs the shared rules at the default 60 physics ticks per second. It sends each client `[localSlot, countdown, winner, cars]` every third tick (20 Hz). A winner of -1 means the race is ongoing.
4. `scripts/circuit.gd` converts distance and lateral offset into a 3D pose, smooths the motion between updates and follows the local kart. The HUD reads the same race state.

The server reuses the last input between packets. There is no client prediction, so network latency affects steering. A disconnect or ten seconds without input resets the room for both players. After a finish the server releases the room within five seconds. Keep both clients visible during testing; background tabs can be suspended.

## Verification

From the project root:

```powershell
$godot = 'C:\Godot\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --import
& $godot --headless --script res://tools/verify_race.gd
```

The check moves a curve point in memory, verifies the road and simulation follow it, restores it and tests pilot selection, the start lock, turbo use and recharge, a complete race, close finishes and simulated multi-touch input. For a network smoke test, follow [deployment](deployment.md), enter Online in two windows with different pilots, accelerate in one, and check both views agree on the leader. Exit one and verify the other returns to the menu. Repeat with a physical controller and phone before release.
