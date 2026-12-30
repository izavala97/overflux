# Overflux race server

One headless Godot process runs **one room for two players**. The browser draws the race; the server decides which inputs are valid, advances both karts and selects the winner. Python is only a development launcher and static file server. Practice mode runs the same simulation locally.

## Start the room

For the complete game, follow [local setup](../docs/deployment.md). To run just the room, use the Overflux project root as the working directory. No Web export, Python, container engine or database is needed for the room itself.

```sh
godot --headless --script res://server/server.gd
```

Replace `godot` with the Godot 4.8 executable on your system. The default address is `127.0.0.1:9080`. To accept traffic from a trusted LAN or a container ingress, append `-- --lan`. The first `--` separates Godot options from game arguments. This binds **all IPv4 interfaces**, not just Wi-Fi. Do not expose the unencrypted port directly to the Internet.

Success: `Overflux listening on 127.0.0.1:9080` or `Overflux listening on 0.0.0.0:9080`. The [local launcher](../start-local.py) reads this message to detect startup. An invalid course or failed bind exits with code 1. Stop a standalone room with Ctrl+C; no race state survives a restart.

The [Linux container](Containerfile) passes `-- --lan --health`. The second flag enables a TCP health listener on 9081 after the race socket binds. Azure probes target only 9081, never the game port. This listener accepts and closes connections; it is not an HTTP endpoint. Only 9080 receives proxied WebSocket traffic. Run `godot --headless --script res://tools/verify_room.gd` with an empty local room to connect two pilots and verify movement. Append `-- wss://<host>/race` for a remote smoke test; this occupies both slots temporarily.

## How a race works

1. [server.gd](server.gd) assigns slots in connection order. A third connection is closed, not queued. The first valid message fixes each player's pilot. Both players can choose the same pilot.
2. Both clients send controls even while waiting. Once both pilots are known, the shared [race rules](../scripts/race.gd) start a three-second countdown. There are no snapshots while waiting for the second pilot.
3. At the default 60 physics ticks per second, the server applies the last controls received from each player. Every third tick it sends a snapshot to each client. Each browser renders its own camera from the local slot.
4. The first kart to complete three laps wins. The server keeps sending the final state for about five seconds before releasing the room, unless a disconnect resets it earlier.

### WebSocket contract

Use UTF-8 JSON arrays, not HTTP polling. See the [client](../scripts/main.gd) for the corresponding sender and receiver.

| Direction | Example or shape | Meaning |
| --- | --- | --- |
| Browser to room, up to 30 Hz | `[1,-0.5,1,false]` | Luma, half left, full acceleration, no turbo request |
| Room to browser, about 20 Hz | `[localSlot,countdown,winner,cars]` | Slot 0 or 1, seconds remaining, winning slot or -1, both kart states |

Pilot 0 is Kiro, 1 is Luma. Steering and signed throttle must be finite numbers in `[-1,1]`; negative throttle brakes. Turbo must be a Boolean. The sender cannot set distance, speed or position. Each car contains `pilot`, `distance`, `lane`, `speed`, `angle`, `charge` and `boost`. Both builds must use the same [course](../scenes/sunset_quay.tres) to turn distance and lane into world coordinates.

## Operations

| Symptom or log | Check |
| --- | --- |
| Waiting indefinitely | The first player is connected. A second player must join the same process and send a valid input. |
| `Player disconnected` | A peer closed or sent no input for over 10 seconds. Check background-tab suspension and any monitoring probes on 9080. |
| `Invalid input` | A packet exceeded 128 bytes or failed validation. Verify both clients use the matching release. |
| `Connection interrupted` | Sending a snapshot failed. Check the connection and reverse proxy. |
| `Race complete` | Normal release after the result screen. |

Errors reset **both** slots. The client allows 60 seconds for a cold connection and five seconds without snapshots during a race. There is no reconnect, authentication, persistence or room selection. A public URL is not an access control: anyone who reaches the service can take a slot.

See [deployment and rollback](../docs/deployment.md#remote-deployment-plan) for the hosting model and release process.
