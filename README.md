# Overflux

A two-player arcade racer for Godot 4.8 and WebGL 2. Race Kiro or Luma around Sunset Quay, collect a turbo on the striped mint pads and finish three laps first. Both pilots have the same handling. The interface follows the system language (Spanish or English).

## Play

[Play Overflux in a browser](https://white-sea-0facfc010.8.azurestaticapps.net/). Choose Practice or open Online on two devices. There is one shared room. The first connection after idle time may take up to a minute.

Open `project.godot` in Godot and press **F5**, then **P** for solo practice. No server is needed for practice in the editor.

To [edit the course](docs/development.md#edit-sunset-quay), open `scenes/sunset_quay.tscn` and select the root Path3D. The road updates as you move curve points.

For local multiplayer, run `python start-local.py` on Windows or `python3 start-local.py` on Linux. Append `--lan` for a second device on trusted Wi-Fi. [See setup and hosting details](docs/deployment.md). Open the printed URL on each device, select a pilot and choose **Online**. The second player triggers the countdown. There is one room for two players, not a public matchmaking service.

| Action | Keyboard | Xbox | Touch (landscape) |
| --- | --- | --- | --- |
| Select pilot | Left / Right or A / D | D-pad left / right | Tap the name |
| Online / practice | Enter / P | A / X | Tap the mode |
| Accelerate | W or Up | RT or A | Gas |
| Brake | S or Down | LT or B | Brake |
| Steer | A / D or Left / Right | Left stick | < / > |
| Turbo | Space | X | Turbo |
| Exit to menu | Esc | View | Exit |

Press a controller button after focusing the browser tab to activate gamepad input. Use localhost or HTTPS for browser gamepad support.

## Documentation

- [Mechanics and prototype limits](docs/mechanics.md)
- [Development, network flow and tests](docs/development.md)
- [Editable artwork and procedural road](docs/art-assets.md)
- [Authoritative server, WebSocket messages and troubleshooting](server/README.md)
- [Web export, local multiplayer and hosting](docs/deployment.md)
