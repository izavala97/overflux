# Overflux race server

One headless Godot process manages up to **32 independent rooms with two players each**, counting waiting rooms. This is a safety limit, not a capacity guarantee. The browser draws the race; the server decides which controls are valid, advances both karts and selects the winner. Python is only a development launcher and static file server. Practice mode runs the same simulation locally.

## Start the room

For the complete game, follow [local setup](../docs/deployment.md). To run just the room, use the Overflux project root as the working directory. No Web export, Python, container engine or database is needed for the room itself.

```sh
godot --headless --script res://server/server.gd
```

Replace `godot` with the Godot 4.8 executable on your system. The default address is `127.0.0.1:9080`. To accept traffic from a trusted LAN or a container ingress, append `-- --lan`. The first `--` separates Godot options from game arguments. This binds **all IPv4 interfaces**, not just Wi-Fi. Do not expose the unencrypted port directly to the Internet.

Success: `Overflux listening on 127.0.0.1:9080` or `Overflux listening on 0.0.0.0:9080`. The [local launcher](../start-local.py) reads this message to detect startup. An invalid course or failed bind exits with code 1. Stop a standalone room with Ctrl+C; no race state survives a restart.

The [Linux container](Containerfile) passes `-- --lan --health`. The second flag enables a TCP health listener on 9081 after the race socket binds. Azure probes target only 9081, never the game port. This listener accepts and closes connections; it is not an HTTP endpoint. Only 9080 receives proxied WebSocket traffic. Run `godot --headless --script res://tools/verify_room.gd` on an isolated local server to test multiple rooms. Append `-- wss://<host>/race` for a remote smoke test using one new private room.

## How a race works

1. [server.gd](server.gd) accepts a WebSocket, then validates a lobby request before assigning a slot. A private host receives an unused random six-digit number. Only an exact join request can claim the second slot. Quick race uses a separate non-numeric queue, never an open invitation.
2. The first pilot waits up to five minutes. Both pilots may choose the same vehicle. The second valid player triggers the three-second countdown. Missing and full invitations reject only the requester.
3. A room owns its own [simulation](../scripts/race.gd), two sets of controls and its own clocks. At the default 60 physics ticks per second the server holds steering and throttle between changes, consumes turbo taps once, and sends a snapshot every third tick. It never trusts client positions or results.
4. The first kart to complete three laps wins. A final snapshot is sent immediately. After five seconds or a disconnect the server releases that room and its code. Other races continue.

### WebSocket contract

Both builds must ship the same [protocol](../scripts/protocol.gd) and [centerline](../scenes/sunset_quay.tres). Only the lobby uses JSON text frames. Race updates use binary WebSocket frames, not HTTP polling.

| Direction | Example or shape | Meaning |
| --- | --- | --- |
| First client message | `["create",0,""]`, `["join",1,"123456"]` or `["quick",0,""]` | Action, pilot (0 Kiro or 1 Luma), code as text. Max 64 bytes. |
| Server to first player | `["waiting","123456"]` or `["waiting",""]` | Private code or public queue. The second player goes directly to the countdown. |
| Client input | 3 bytes | Steering and signed throttle mapped from -1..1 to 0..254 (127 neutral); turbo is 0 or 1. Changes at up to 30 Hz, heartbeat every two seconds. |
| Server race snapshot | 46 bytes | Four-byte header and two 21-byte cars. The same state is encoded once and sent with the recipient's slot. |

The header is slot (u8), winner plus one (u8, zero while racing), countdown in milliseconds (u16). Each car starts with a flags byte (bit 0 pilot, bit 1 charged), followed by distance, lateral position, speed, heading offset and remaining boost as five little-endian float32 values. Use Godot's packed byte encoders and decoders on both ends.

## Operations

| Symptom or WebSocket close reason | Check |
| --- | --- |
| `missing`, `full`, `expired` | The code is unknown, already in use by two players, or the five-minute lobby expired. Create a new room. |
| `busy` | All rooms are occupied. Existing invites with a free slot can still be joined. |
| `left` | A peer closed or did not send input for 12 seconds. Waiting private hosts have until lobby expiry to share their code. |
| `protocol` | Request or control packet failed validation. Verify both clients use the matching release. |
| `network` | Sending a snapshot failed. Check the connection and reverse proxy. |
| `complete` | Normal release after the result screen. |

The client allows 60 seconds for a cold connection and five seconds without snapshots during a race. Keep a single active replica: the invitation table is process-local. Codes are short-lived invitations, not identity checks. There is no account authentication, persistence or reconnect. Do not share a code publicly if you want to race only a friend.

See [deployment and rollback](../docs/deployment.md#remote-deployment-plan) for the hosting model and release process.
