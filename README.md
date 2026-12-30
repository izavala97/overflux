# Overflux

A two-player arcade racer for Godot 4.8 and WebGL 2. Race Kiro or Luma around Sunset Quay, collect a turbo on the mint arrow pads and finish three laps first. Both pilots have the same handling. The interface follows the system language (Spanish or English).

## Play

[Play the published version](https://white-sea-0facfc010.8.azurestaticapps.net/). The first connection after idle time may take up to a minute. Every push to `main` runs [one workflow](.github/workflows/ci.yml) that tests the game, verifies the live server and publishes the matching Web build. Pull requests only run tests. See [release instructions](docs/deployment.md#release-from-github-actions).

Open `project.godot` in Godot and press **F5**, then **P** for solo practice. No server is needed for practice in the editor.

To [edit the course](docs/development.md#edit-sunset-quay), open `scenes/sunset_quay.tscn` and select the root Path3D. The road updates as you move curve points.

### Race a friend

1. For local multiplayer, run `python start-local.py` on Windows or `python3 start-local.py` on Linux. Append `--lan` for a second device on trusted Wi-Fi. Open the printed URL on both devices. [Setup and hosting details](docs/deployment.md).
2. Pick a pilot and select **Create room**. Send the six digits to your friend. Keep the lobby open. A waiting code expires after five minutes.
3. Your friend selects **Join by code**, types the number or uses the keypad, then selects **Join**. The countdown starts automatically. Each race has two slots; other friends can create their own independent rooms on the same server.

**Quick race** pairs two players without a code and never fills a private room. **Practice** does not connect to a server. Leaving a match closes that room only.

| Action | Keyboard | Xbox | Touch (landscape) |
| --- | --- | --- | --- |
| Select pilot | Left / Right or A / D | D-pad left / right | Tap the name |
| Choose mode | Up / Down, Enter | D-pad up / down, A | Tap the mode |
| Create room / join by code | C / J | Y / RB | Tap the mode |
| Enter code | Digits, Backspace, Enter | D-pad, A to select, X to erase | Keypad, then Join |
| Copy invitation | C or Enter | A | Copy code |
| Practice | P | X | Practice |
| Accelerate | W or Up | RT or A | Gas |
| Brake | S or Down | LT or B | Brake |
| Steer | A / D or Left / Right | Left stick | < / > |
| Turbo | Space | X | Turbo |
| Exit to menu | Esc | View | Exit |

Press a controller button after focusing the browser tab to activate gamepad input. Use localhost or HTTPS for browser gamepad support.

## Documentation

- [Mechanics and prototype limits](docs/mechanics.md)
- [Development, network flow and tests](docs/development.md)
- [Editable Blender models, fonts and procedural road](docs/art-assets.md)
- [Authoritative server, WebSocket messages and troubleshooting](server/README.md)
- [Web export, local multiplayer and hosting](docs/deployment.md)
